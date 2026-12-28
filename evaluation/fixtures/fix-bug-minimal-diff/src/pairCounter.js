export function createCounter(initialCount = 0) {
  let count = initialCount;

  return {
    addPair() {
      const next = count + 1;
      count = next;
      count = next;
    },
    value() {
      return count;
    },
  };
}
