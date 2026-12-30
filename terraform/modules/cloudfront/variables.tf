variable "name" {
  description = "Workload/cluster identifier used in the distribution comment."
  type        = string
}

variable "enabled" {
  description = "Whether to create the CloudFront distribution."
  type        = bool
  default     = false
}

variable "alb_origin_domain" {
  description = "Public DNS hostname of the Kubernetes-provisioned AWS ALB origin."
  type        = string
  default     = ""
}

variable "price_class" {
  description = "CloudFront edge price class (PriceClass_100 covers US/Canada/Europe at lowest cost)."
  type        = string
  default     = "PriceClass_100"
}

variable "origin_read_timeout" {
  description = "Seconds CloudFront waits for a response from the ALB origin."
  type        = number
  default     = 60
}

