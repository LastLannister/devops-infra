variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "ap-south-1"
}

variable "spring_boot_endpoint" {
  type        = string
  description = "Public ngrok URL pointing to your local Spring Boot upload endpoint"
  default     = "https://uptown-utopia-skyrocket.ngrok-free.dev"
}

variable "spring_boot_jwt_token" {
  type        = string
  description = "JWT access token accepted by the Spring Boot API (without the Bearer prefix)"
  sensitive   = true
  default     = "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJqb2huX2RvZSIsImlhdCI6MTc5NzkzNDkzMywiZXhwIjoxNzk3OTM4NTMzfQ.IXl3APLtF9X5EC1oOWhMpB9FQh1GVCVWzQb_reFFKNY"
}





