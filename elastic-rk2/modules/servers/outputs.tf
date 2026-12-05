output "workstation_public_ip" {
  description = "Public IP of the workstation instance"
  value       = aws_instance.workstation.public_ip
}

output "control_plane_private_ips_list" {
  description = "Ordered list of private IPs for control plane instances"
  value       = aws_instance.control_plane[*].private_ip
}
