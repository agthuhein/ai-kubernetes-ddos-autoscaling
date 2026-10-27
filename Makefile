CLUSTER := ai-ddos-lab
export KUBECONFIG ?= $(HOME)/.kube/config

.PHONY: help cluster verify teardown grafana prometheus app status

help:
	@echo "make cluster     - create kind cluster, monitoring, Bookinfo, then verify (Step 1)"
	@echo "make verify      - re-run client-IP and HTTP checks"
	@echo "make status      - show nodes and pods"
	@echo "make grafana     - port-forward Grafana to http://localhost:3000"
	@echo "make prometheus  - port-forward Prometheus to http://localhost:9090"
	@echo "make app         - port-forward productpage to http://localhost:9080/productpage"
	@echo "make teardown    - delete the kind cluster"

cluster:
	./cluster/setup.sh

verify:
	./cluster/verify.sh

status:
	kubectl get nodes -L testbed/role
	kubectl get pods -A -o wide

grafana:
	@echo "Grafana: http://localhost:3000  user: admin  password: $$(kubectl -n monitoring get secret kps-grafana -o jsonpath='{.data.admin-password}' | base64 --decode)"
	kubectl -n monitoring port-forward svc/kps-grafana 3000:80

prometheus:
	kubectl -n monitoring port-forward svc/kps-prometheus 9090:9090

app:
	kubectl -n bookinfo port-forward svc/productpage 9080:9080

teardown:
	./cluster/teardown.sh
