#!/bin/zsh
# shellcheck disable=SC1071 # zsh script; ShellCheck cannot parse zsh
set -e

CURRENT_CONTEXT=$(kubectl config current-context)

if [ "$CURRENT_CONTEXT" != "docker-desktop" ]; then
  echo "Current kubectl context is $CURRENT_CONTEXT, not docker-desktop. Setting context to docker-desktop."
  kubectl config use-context docker-desktop
else
  echo "Current kubectl context is docker-desktop."
fi

echo "Installing dependencies..."

if helm status ingress-nginx -n ingress-nginx &> /dev/null; then
  echo "Release ingress-nginx exists."
else
echo "Installing ingress-nginx..."
helm upgrade --install ingress-nginx ingress-nginx \
  --repo https://kubernetes.github.io/ingress-nginx \
  --namespace ingress-nginx --create-namespace
fi

# PostgreSQL, MongoDB and Redis (Valkey) from the official images: datastores.yaml.
# An install from before this file still runs them as Bitnami Helm releases. Uninstall those
# (helm uninstall postgresql mongodb redis) and rerun this script to switch.
if helm status postgresql &> /dev/null || helm status mongodb &> /dev/null || helm status redis &> /dev/null; then
  echo "Bitnami datastore releases exist; keeping them. Run 'helm uninstall postgresql mongodb redis' first to switch to datastores.yaml."
else
  echo "Installing PostgreSQL, MongoDB and Redis..."
  kubectl apply -f datastores.yaml
  for store in statefulset/postgresql statefulset/mongodb deployment/redis; do
    kubectl rollout status "$store" --timeout=10m
  done
fi

if helm status temporal &> /dev/null; then
  echo "Release temporal exists."
else
  echo "Installing Temporal..."
  helm upgrade --install --repo https://go.temporal.io/helm-charts -f temporal.yaml temporal temporal --wait --timeout 10m
fi

echo "Installing LlamaIndex local chart..."
helm upgrade --install llamacloud ../../llamacloud -f values.yaml --wait --timeout 10m

echo "LlamaIndex local installation complete."
echo "Waiting for Ingress to be registered..."

sleep 10

echo "You can access the services via the following URLs: http://localhost"

open "http://localhost"