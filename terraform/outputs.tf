output "public_ip" {
  value = aws_eip.this.public_ip
}

output "ssh" {
  value = "ssh ubuntu@${aws_eip.this.public_ip}"
}
