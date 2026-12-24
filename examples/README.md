# Examples

Variable files for the root module. Copy one to a `.tfvars` file (ignored by
Git), edit it, and pass it with `-var-file`.

| File | Shows |
|------|-------|
| `low-cost.tfvars.example` | NAT gateway instead of the firewall, no user pool |
| `cross-subscription.tfvars.example` | Hub in another subscription, with gateway transit |

```sh
cp examples/low-cost.tfvars.example low-cost.tfvars
tofu plan -var-file=low-cost.tfvars
```
