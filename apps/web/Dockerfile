FROM node:20.11.1-alpine
WORKDIR /app
COPY package.json package-lock.json* /app/
RUN npm install
COPY . /app
EXPOSE 2000
CMD ["npm","run","dev","--","--host","0.0.0.0","--port","2000"]
