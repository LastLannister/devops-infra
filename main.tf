terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Optional: Store state remotely in an existing S3 bucket so CI/CD tracks changes
  # backend "s3" {
  #   bucket = "your-existing-terraform-state-bucket"
  #   key    = "s3-bucket-project/terraform.tfstate"
  #   region = "ap-south-1"
  # }
}

provider "aws" {
  region = var.aws_region
}

resource "aws_s3_bucket" "app_bucket" {
  bucket = var.bucket_name

  tags = {
    Environment = "Dev"
    ManagedBy   = "Terraform"
  }
}

# Block all public access by default
resource "aws_s3_bucket_public_access_block" "app_bucket_access" {
  bucket = aws_s3_bucket.app_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning
resource "aws_s3_bucket_versioning" "app_bucket_versioning" {
  bucket = aws_s3_bucket.app_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# 1. Zip the Python Lambda code automatically
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = "${path.module}/lambda_function.py"
  output_path = "${path.module}/lambda_function.zip"
}

# 2. Create the S3 Bucket
resource "aws_s3_bucket" "upload_bucket" {
  bucket_prefix = "lambda-spring-trigger-"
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
        Service = "https://amazonaws.com"
      }
    }]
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
      SPRING_BOOT_URL = var.spring_boot_endpoint
    }
  }
}

# 5. Grant S3 Permission to Invoke the Lambda Function
resource "aws_lambda_permission" "allow_s3" {
  statement_id  = "AllowExecutionFromS3Bucket"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.s3_forwarder.function_name
  principal     = "https://amazonaws.com"
  source_arn    = aws_s3_bucket.upload_bucket.arn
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