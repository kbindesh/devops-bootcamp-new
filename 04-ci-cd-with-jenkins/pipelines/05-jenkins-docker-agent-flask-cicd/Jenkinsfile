pipeline {
    agent none

    environment {
        CONTAINER_NAME = "flask-prod-app"
        APP_NAME       = "flask-jenkins-lab"
    }

    stages {
        stage('Test in Python Container') {
            agent {
                docker {
                    image 'python:3.11-slim'
                    args '-u root:root'
                }
            }
            steps {
                echo 'Installing dependencies and running pytest...'
                sh '''
                    pip install --no-cache-dir -r requirements.txt
                    pytest -v
                '''
            }
        }

        stage('Build, Push & Deploy') {
            agent {
                docker {
                    image 'docker:27-cli'
                    args '-v /var/run/docker.sock:/var/run/docker.sock -u root:root'
                }
            }
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-creds',
                    usernameVariable: 'DOCKER_USER',
                    passwordVariable: 'DOCKER_PASS'
                )]) {
                    sh '''
                        echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin

                        IMAGE_TAG="$DOCKER_USER/$APP_NAME"
                        docker build -t $IMAGE_TAG:$BUILD_NUMBER -t $IMAGE_TAG:latest .
                        docker push $IMAGE_TAG:$BUILD_NUMBER
                        docker push $IMAGE_TAG:latest

                        docker stop $CONTAINER_NAME || true
                        docker rm $CONTAINER_NAME || true
                        docker run -d --name $CONTAINER_NAME -p 5000:5000 $IMAGE_TAG:latest
                    '''
                }
            }
        }
    }

    post {
        always {
            node('built-in') {
                cleanWs()
            }
        }
    }
}
