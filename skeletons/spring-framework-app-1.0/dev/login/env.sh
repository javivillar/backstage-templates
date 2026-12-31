# The login of the application in the IDE: its own throw-away Keycloak (container `login` of devfile.yaml, realm.json),
# behind the address of the web. The IDE writes that address in its flattened devfile. Read by the tasks: . dev/login/env.sh
WEB_URL=$(sed -n 's|.*endpoint-url: \(https://[^/ ]*-web\.[^/ ]*\).*|\1|p' "${DEVWORKSPACE_FLATTENED_DEVFILE:?this is only for the IDE of the platform}" | head -1)
: "${WEB_URL:?the IDE does not say the address of the web: is there an endpoint \"web\" in devfile.yaml?}"
export WEB_URL RQ_OIDC_ISSUER="$WEB_URL/auth/realms/dev" RQ_OIDC_CLIENT_ID=${{ values.name }}
export RQ_OIDC_JWKS_URL=http://localhost:8080/auth/realms/dev/protocol/openid-connect/certs
