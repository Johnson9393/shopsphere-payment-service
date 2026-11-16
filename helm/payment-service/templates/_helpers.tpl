{{- define "app.name" -}}
{{- .Chart.Name }}
{{- end }}

{{- define "app.dbEnv" -}}
- name: PAYMENT_DB_SSLMODE
  value: require
- name: PAYMENT_DB_HOST
  valueFrom:
    secretKeyRef:
      name: payment-db
      key: host
- name: PAYMENT_DB_READ_HOST
  valueFrom:
    secretKeyRef:
      name: payment-db
      key: reader
- name: PAYMENT_DB_PORT
  valueFrom:
    secretKeyRef:
      name: payment-db
      key: port
- name: PAYMENT_DB_USER
  valueFrom:
    secretKeyRef:
      name: payment-db
      key: username
- name: PAYMENT_DB_PASSWORD
  valueFrom:
    secretKeyRef:
      name: payment-db
      key: password
- name: PAYMENT_DB_NAME
  valueFrom:
    secretKeyRef:
      name: payment-db
      key: dbname
- name: JWT_SECRET
  valueFrom:
    secretKeyRef:
      name: payment-application
      key: jwt
{{- end }}
