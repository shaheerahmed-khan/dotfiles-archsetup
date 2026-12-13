---
name: cybersecurity
description: "Use for security audits, hardening, networking, ethical hacking, or defense tasks. Trigger on 'cybersecurity', 'security', 'penetration test', 'vulnerability', 'firewall', 'encryption', 'OWASP', 'CIS benchmarks', 'hardening'."
---

# Cybersecurity

Networking fundamentals, ethical hacking, defense strategies, and system hardening.

## Networking Fundamentals

```
OSI Model:  Physical → Data Link → Network → Transport → Session → Presentation → Application
TCP/IP:     Link → Internet → Transport → Application
Protocols:  HTTP(S), DNS, DHCP, SSH, FTP, SMTP, SNMP, ICMP
Ports:      22(SSH), 80(HTTP), 443(HTTPS), 3306(MySQL), 5432(PostgreSQL), 6379(Redis)
```

## Common Vulnerabilities (OWASP Top 10)

```
1. Broken Access Control    → Enforce least privilege, validate permissions
2. Cryptographic Failures   → Use TLS 1.3, encrypt at rest, proper key management
3. Injection                → Parameterized queries, input validation, WAF
4. Insecure Design          → Threat modeling, secure design patterns
5. Security Misconfiguration → Hardened defaults, disable debug mode in prod
6. Vulnerable Components    → Dependency scanning, SBOM, pin versions
7. Auth Failures            → MFA, rate limiting, secure session management
8. Data Integrity Failures  → Signed updates, CI/CD pipeline security
9. Logging Failures         → Structured logging, alert on suspicious activity
10. SSRF                    → Input validation, allowlists, network segmentation
```

## Secure Coding Practices

### Input Validation
```python
import re
from pydantic import BaseModel, EmailStr, validator

class CreateUserRequest(BaseModel):
    email: EmailStr
    name: str
    age: int

    @validator('name')
    def name_must_be_safe(cls, v):
        if not re.match(r'^[a-zA-Z\s]{1,100}$', v):
            raise ValueError('Invalid name')
        return v.strip()

    @validator('age')
    def age_must_be_reasonable(cls, v):
        if not 0 <= v <= 150:
            raise ValueError('Invalid age')
        return v
```

### SQL Injection Prevention
```python
# BAD: string formatting
query = f"SELECT * FROM users WHERE id = {user_input}"

# GOOD: parameterized query
cursor.execute("SELECT * FROM users WHERE id = %s", (user_input,))

# GOOD: ORM (SQLAlchemy)
user = session.query(User).filter(User.id == user_input).first()
```

### XSS Prevention
```typescript
// BAD: innerHTML
element.innerHTML = userInput;

// BAD: dangerouslySetInnerHTML
<div dangerouslySetInnerHTML={{__html: userInput}} />

// GOOD: textContent
element.textContent = userInput;

// GOOD: React auto-escapes in JSX
<div>{userInput}</div>
```

## System Hardening (Linux/CIS Benchmarks)

```bash
# SSH hardening
sed -i 's/^#PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
sed -i 's/^#PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
sed -i 's/^#X11Forwarding.*/X11Forwarding no/' /etc/ssh/sshd_config

# Firewall (UFW)
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp    # SSH
ufw allow 443/tcp   # HTTPS
ufw enable

# Automatic updates
apt install unattended-upgrades
dpkg-reconfigure -plow unattended-upgrades

# File permissions
chmod 600 /etc/shadow
chmod 644 /etc/passwd
chmod 700 /root
```

## Penetration Testing Methodology

```
1. Reconnaissance    → OSINT, Nmap, DNS enumeration
2. Scanning          → Vulnerability scanning, port scanning
3. Gaining Access    → Exploit vulnerabilities, credential attacks
4. Maintaining Access → Persistence, privilege escalation
5. Covering Tracks   → Log cleanup (ethical only)
6. Reporting         → Document findings, remediation steps
```

## Essential Tools

| Tool | Purpose |
|------|---------|
| Nmap | Network scanning |
| Burp Suite | Web application testing |
| Metasploit | Exploitation framework |
| John the Ripper | Password cracking |
| Wireshark | Network analysis |
| OWASP ZAP | Web vulnerability scanner |
| ClamAV | Antivirus (Linux) |
| fail2ban | Brute-force protection |

## Integration Points

| Pair With | For |
|-----------|-----|
| `security-audit` | Code security review |
| `api-design` | Secure API patterns |
| `shell-robust` | Secure scripting |
| `db-schema` | Data encryption at rest |
