# Alpine-basiertes Image mit Java 25 von Azul Zulu.
# Azul, weil das Projekt (gradle/gradle-daemon-jvm.properties) genau diese JDK
# erwartet - sonst wuerde Gradle sie herunterladen, was auf Alpine fehlschlaegt.
# (Base-Image spaeter wechselbar, z.B. auf Ubuntu.)
FROM azul/zulu-openjdk-alpine:25

# Werkzeuge, die man zum Entwickeln braucht
RUN apk add --no-cache bash git

# Gradle: gleiche Version wie im Wrapper (gradle-wrapper.properties), Pruefsumme von gradle.org
ARG GRADLE_VERSION=9.9.4
ARG GRADLE_SHA256=b2e9488498a2495d12f499d55c9a16fc48b1961ef051d384e13276e333de9f9b
RUN wget -q -O /tmp/gradle.zip "https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip" \
    && echo "${GRADLE_SHA256}  /tmp/gradle.zip" | sha256sum -c - \
    && unzip -q /tmp/gradle.zip -d /opt \
    && ln -s "/opt/gradle-${GRADLE_VERSION}/bin/gradle" /usr/local/bin/gradle \
    && rm /tmp/gradle.zip \
    && gradle --version

# Benutzer mit UID:GID 1000:1000 anlegen (nicht als root arbeiten)
RUN addgroup -g 1000 dev \
    && adduser -u 1000 -G dev -s /bin/bash -D dev

USER dev
WORKDIR /workspace

# JUnit und die anderen Test-Libraries kommen ueber build.gradle
