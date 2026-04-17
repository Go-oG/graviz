class WordFrequency implements Comparable<WordFrequency> {
  final String word;
  final double frequency;
  final int sourceIndex;

  const WordFrequency(this.word, this.frequency, {this.sourceIndex = -1});

  @override
  int compareTo(WordFrequency other) => other.frequency.compareTo(frequency);
}
