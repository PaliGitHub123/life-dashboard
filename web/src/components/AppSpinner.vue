<template>
  <span class="spinner" role="status" aria-label="Lädt …" />
</template>

<style scoped>
.spinner {
  display: inline-block;
  width: 30px;
  height: 30px;
  border: 3px solid var(--line);
  border-top-color: var(--red);
  border-radius: 50%;
  animation: spin 0.8s linear infinite;
}

@keyframes spin {
  to {
    transform: rotate(360deg);
  }
}
</style>
