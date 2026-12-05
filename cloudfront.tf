########################################################
# CloudFront Distribution
########################################################

resource "aws_cloudfront_distribution" "app_distribution" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "Hybrid Connectivity Application"
  web_acl_id      = aws_wafv2_web_acl.cloudfront_waf.arn

  origin {
    domain_name = aws_lb.hub_internal_alb.dns_name
    origin_id   = "hub-internal-alb"

    vpc_origin_config {
      vpc_origin_id = aws_cloudfront_vpc_origin.hub_alb_origin.id
    }
  }

  default_cache_behavior {
    target_origin_id       = "hub-internal-alb"
    viewer_protocol_policy = "redirect-to-https"

    allowed_methods = [
      "DELETE",
      "GET",
      "HEAD",
      "OPTIONS",
      "PATCH",
      "POST",
      "PUT"
    ]

    cached_methods = [
      "GET",
      "HEAD"
    ]

    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = {
    Name = "hybrid-connectivity-cloudfront"
  }
}
data "aws_cloudfront_origin_request_policy" "all_viewer" {
  name = "Managed-AllViewer"
}
data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

output "cloudfront_domain_name" {
  description = "CloudFront Distribution Domain Name"
  value       = aws_cloudfront_distribution.app_distribution.domain_name
}

output "application_url" {
  description = "Public HTTPS URL for Cyber Shield via CloudFront + WAF"
  value       = "https://${aws_cloudfront_distribution.app_distribution.domain_name}"
}