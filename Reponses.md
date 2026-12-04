# TP6 – Réponses aux questions Q1 à Q21

## Q1. Pourquoi un cluster kind lancé dans GitHub Actions ne permet-il pas de constater un déploiement continu ?

Un cluster `kind` lancé dans GitHub Actions est temporaire : il est supprimé à la fin du job. On ne peut donc pas observer durablement l'application en ligne ni vérifier ses mises à jour après plusieurs `git push`.

## Q2. Pourquoi stocker le kubeconfig dans un secret GitHub plutôt que dans le dépôt ? Quelle est la différence entre un secret et une variable ?

Le kubeconfig contient des informations sensibles, notamment un token d'accès au cluster ; il doit donc être protégé dans les secrets de l'Environment `production`. Un secret est masqué dans les logs GitHub Actions, contrairement à une variable qui sert principalement à stocker des informations non sensibles.

## Q3. Pourquoi installer les dépendances avant de copier le code dans le Dockerfile ?

Docker utilise le cache pour éviter de refaire les étapes qui n'ont pas changé. Comme `requirements.txt` change moins souvent que le code source, les dépendances peuvent rester en cache et accélérer les reconstructions de l'image.

## Q4. Pourquoi utiliser `USER appuser` plutôt que root ?

Exécuter l'application avec un utilisateur non privilégié limite les risques en cas de faille ou de compromission du conteneur. OpenShift applique des règles de sécurité strictes et évite notamment l'exécution des conteneurs avec des privilèges administrateur.

## Q5. Un collègue écrit un fichier k8s/deployment.yml avec une faute dans la structure YAML Quel job de la CI détecte une erreur dans la structure YAML de deployment.yml ?

Le job `k8s-validate`, grâce à kubeconform, détecte les erreurs dans les manifestes Kubernetes. Il est préférable de les détecter pendant la CI, avant le déploiement, afin d'éviter de provoquer une erreur dans le cluster de production.

## Q6. Pourquoi utiliser `ref: ${{ github.event.workflow_run.head_sha }}` dans actions/checkout ?

Cela garantit que le CD récupère exactement le commit qui a déclenché la CI. Sans cette référence, un second push pourrait modifier la branche `main` pendant le CD et entraîner le déploiement d'un code différent de celui testé.

## Q7. Pourquoi publier l'image avec un tag SHA en plus de latest ?

Le tag SHA identifie précisément la version de l'image correspondant à un commit, ce qui facilite la traçabilité et le retour arrière. Le tag `latest` désigne simplement la dernière version publiée, mais ne garantit pas l'identification d'une version précise.

## Q8. Comment sha_short passe-t-il d'une étape à l'autre, puis d'un job à l'autre ?

L'étape possède un `id: meta` et écrit `sha_short` dans `$GITHUB_OUTPUT`. Le job expose ensuite cette valeur avec `outputs`, puis un autre job peut la récupérer grâce à `needs.docker-build-push.outputs.image_tag`.

## Q9. Quelle est la différence entre terraform validate et terraform plan ? Lequel a besoin d'accéder au cluster ?

`terraform validate` vérifie la syntaxe et la cohérence de la configuration sans modifier les ressources. `terraform plan` compare la configuration à l'infrastructure existante pour prévoir les changements et nécessite l'accès au cluster dans ce TP.

## Q10. Pourquoi -auto-approve est-il indispensable dans GitHub Actions ? Quel garde-fou le remplace ?

GitHub Actions est automatisé et ne peut pas attendre une confirmation interactive de l'utilisateur. Le garde-fou est l'exécution préalable de `terraform plan -out=tfplan`, puis l'application exacte de ce plan avec `terraform apply -auto-approve tfplan`.

## Q11. Pourquoi la deuxième exécution Terraform a-t-elle échoué en 5.5 ? Que contient le state ?

La deuxième exécution a échoué parce que le runner précédent avait été supprimé avec son state local. Terraform ne savait donc plus que la ConfigMap existait déjà et a essayé de la recréer ; le state contient les informations sur les ressources gérées et leur état connu.

## Q12. Où le state est-il stocké maintenant ? Pourquoi ne faut-il jamais le committer dans Git ?

Le state est maintenant stocké dans un Secret Kubernetes du namespace OpenShift grâce au backend `kubernetes`. Il ne faut pas le committer dans Git car il peut contenir des informations sensibles et des données sur l'infrastructure ; les fichiers `.tfstate` sont donc exclus par `.gitignore`.

## Q13. Quelle est la différence entre readinessProbe et livenessProbe ? Laquelle empêche un pod défectueux de recevoir du trafic pendant une m.a.j ?

`readinessProbe` vérifie si le pod est prêt à recevoir des requêtes, tandis que `livenessProbe` vérifie si le conteneur fonctionne toujours et doit être redémarré si nécessaire. C'est la `readinessProbe` qui empêche un pod non prêt de recevoir du trafic.

## Q14. À quoi sert maxUnavailable: 0. Que garantit-il aux utilisateurs pendant un déploiement ?

`maxUnavailable: 0` garantit qu'aucun pod disponible ne sera supprimé avant que son remplaçant soit prêt. Cela permet de maintenir le nombre de pods disponibles pendant une mise à jour et d'éviter une interruption de service.

## Q15. Pourquoi k8s-deploy déclare-t-il needs: [terraform-infra, docker-build-push] ?

Même si `terraform-infra` dépend déjà de `docker-build-push`, le job Kubernetes doit aussi déclarer cette dépendance pour accéder directement à `needs.docker-build-push.outputs.image_tag`. Cela garantit également que les deux jobs nécessaires sont terminés avant le déploiement.

## Q16. Quelle est la différence entre un Service et une Route ? Pourquoi a-t-on besoin des deux ?

Un Service fournit une adresse interne stable permettant d'accéder aux pods et de répartir le trafic entre eux. Une Route OpenShift expose ce Service à l'extérieur du cluster avec une URL publique accessible depuis un navigateur.

## Q17. Pourquoi HTTP fonctionnait-il alors que HTTPS affichait « Application is not available » alors que les pods étaient en bonne santé ?

La Route initiale ne possédait pas de configuration TLS : elle acceptait HTTP, mais ne pouvait pas gérer les connexions HTTPS. L'ajout de `termination: edge` permet au routeur OpenShift de gérer le certificat HTTPS et `Redirect` redirige HTTP vers HTTPS.

## Q18. Pourquoi le workflow CD apparaît-il alors qu'il n'a rien déployé ? Quelle ligne en est responsable ?

Le déclencheur `workflow_run` lance le workflow CD lorsque la CI est terminée, même si celle-ci a échoué. La condition `if: ${{ github.event.workflow_run.conclusion == 'success' }}` empêche alors les jobs de déploiement de s'exécuter si la CI est rouge.

## Q19. Pourquoi le nouveau titre n'est-il visible qu'après le déploiement des nouveaux pods ?

Les variables d'environnement provenant de la ConfigMap sont chargées au démarrage du conteneur. Les nouveaux pods doivent donc être créés pour récupérer la nouvelle valeur de `APP_NAME` et afficher le nouveau titre dans la documentation FastAPI.

## Q20. Que se passe-t-il lorsque kubectl rollout status --timeout=120s ne trouve pas de pods prêts ? Pourquoi les utilisateurs ne voient-ils pas l'erreur ?

Après 120 secondes sans pods prêts, la commande échoue et le job CD devient rouge. Grâce à `readinessProbe` et `maxUnavailable: 0`, les anciens pods restent disponibles et continuent de recevoir le trafic, ce qui permet aux utilisateurs de ne pas voir l'erreur du nouveau déploiement.

## Q21. Pourquoi oc rollout undo ne suffit-il pas à lui seul ? Quelle action Git est indispensable ?

`oc rollout undo` restaure immédiatement la version précédente dans le cluster, mais ne corrige pas le code source dans Git. Il faut donc exécuter `git revert HEAD`, puis `git push`, afin que le dépôt contienne également la version corrigée et que le prochain déploiement ne réintroduise pas l'erreur.

---
### Une capture de la console OpenShift (Pods Running) et l'URL HTTPS de votre application.
![alt text](image.png)
***les pods***
![alt text](image-1.png)
***URL de l'application***
