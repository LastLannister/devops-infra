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





