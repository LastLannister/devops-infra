terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  backend "s3" {
    bucket  = "s3-bucket-local0"
    key     = "s3-app/terraform.tfstate"
    region  = "ap-south-1" # Match your bucket's region
    encrypt = true
  }
}

# 4. Matching Resource block (top level)
resource "aws_s3_bucket" "my_bucket" {
  bucket = "s3-bucket-local0"
}
# Optional: Store state remotely in an existing S3 bucket so CI/CD tracks changes
# backend "s3" {
#   bucket = "your-existing-terraform-state-bucket"
#   key    = "s3-bucket-project/terraform.tfstate"
#   region = "ap-south-1"
# }


provider "aws" {
  region = var.aws_region
}

# 1. Zip the Python Lambda code automatically
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = "${path.module}/lambda_function.py"
  output_path = "${path.module}/lambda_function.zip"
}

import {
  to = aws_s3_bucket.my_bucket
  id = "s3-bucket-local0"
}
import {
  to = aws_iam_role.lambda_role # Replace 'lambda_role' if your resource has a different local name
  id = "s3_to_springboot_lambda_role"
}

import {
  to = aws_lambda_function.s3_forwarder # Replace 'lambda_role' if your resource has a different local name
  id = "s3-to-local-springboot"
}
resource "aws_s3_bucket" "upload_bucket" {
  bucket        = "s3-bucket-local0"
  force_destroy = true
}

# 3. IAM Role for Lambda Execution
resource "aws_iam_role" "lambda_role" {
  name = "s3_to_springboot_lambda_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = join(".", ["lambda", "amazonaws", "com"])
      }
    }]
  })
}

# 4. Attach CloudWatch Logs and S3 Read Permissions to the Lambda Role
resource "aws_iam_role_policy" "lambda_policy" {
  name = "s3_to_springboot_lambda_policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:PutLogEvents",
          "logs:CreateLogGroup",
          "logs:CreateLogStream"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject"
        ]
        Resource = "arn:aws:s3:::*/*"
      }
    ]
  })
}


# Attach basic CloudWatch logging permissions
resource "aws_iam_role_policy_attachment" "lambda_basic_logs" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Attach S3 Read permissions so Lambda can fetch the uploaded object
resource "aws_iam_role_policy" "lambda_s3_read" {
  name = "lambda_s3_read_policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject"]
      Resource = "${aws_s3_bucket.upload_bucket.arn}/*"
    }]
  })
}

# 4. Create the Lambda Function
resource "aws_lambda_function" "s3_forwarder" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = "s3-to-local-springboot"
  role             = aws_iam_role.lambda_role.arn
  handler          = "lambda_function.lambda_handler"
  runtime          = "python3.12"
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      SPRING_BOOT_URL       = var.spring_boot_endpoint
      SPRING_BOOT_JWT_TOKEN = var.spring_boot_jwt_token
    }
  }
}

# 5. Grant S3 Permission to Invoke the Lambda Function
resource "aws_lambda_permission" "allow_s3" {
  statement_id  = "AllowExecutionFromS3Bucket"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.s3_forwarder.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.upload_bucket.arn
}

import {
  to = aws_lambda_permission.allow_s3
  id = "s3-to-local-springboot/AllowExecutionFromS3Bucket"
}


# 6. Configure S3 Event Notification to Trigger Lambda
resource "aws_s3_bucket_notification" "bucket_notification" {
  bucket = aws_s3_bucket.upload_bucket.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.s3_forwarder.arn
    events              = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_lambda_permission.allow_s3]
}


output "s3_bucket_name" {
  value = aws_s3_bucket.upload_bucket.id
}