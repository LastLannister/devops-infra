variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "ap-south-1"
}

variable "spring_boot_endpoint" {
  type        = string
  description = "Public ngrok URL pointing to your local Spring Boot upload endpoint"
  default     = "https://uptown-utopia-skyrocket.ngrok-free.dev/upload"
}

variable "spring_boot_jwt_token" {
  type        = string
  description = "JWT access token accepted by the Spring Boot API (without the Bearer prefix)"
  sensitive   = true
  default     = "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJqb2huX2RvZSIsImlhdCI6MTc5Nzk1MzQ4NSwiZXhwIjoxNzk3OTU3MDg1fQ.-_YzoyBwBlLgFbmQl61KmeLRbNRBF0IvdjhJdiR7sp4"
}





