;; ITa helper of T25 (written by the harness owner; agents run it through
;; tests/ita/T25-run.sh, they do not change it).
;; Writes every Oxygene answer of M5's 2396 run that has a code block as
;; OUTDIR/<task>_<seed>_<think>.pas (the first fenced block, as
;; EvalReport.FirstBlock) with .expected (the task's expected_stdout), and
;; OUTDIR/../m5-expected.tsv: name TAB M5's outcome.
;; Usage: bb m5files.bb TASKS AFTER_JSONL RESULTS_TSV OUTDIR
(require '[cheshire.core :as json] '[clojure.java.io :as io] '[clojure.string :as str])
(defn first-block [text]
  (loop [ls (str/split-lines (or text "")) inside false acc []]
    (cond
      (empty? ls) nil
      (not inside) (recur (rest ls) (str/starts-with? (first ls) "```") acc)
      (= (str/trimr (first ls)) "```") (apply str (map #(str % "\n") acc))
      :else (recur (rest ls) true (conj acc (first ls))))))
(let [[tasks-f after-f results-f out] *command-line-args*
      tasks (into {} (for [l (line-seq (io/reader tasks-f)) :when (not (str/blank? l))
                           :let [t (json/parse-string l true)]] [(:id t) t]))
      m5 (into {} (for [l (rest (line-seq (io/reader results-f)))
                        :let [[m t s th d o] (str/split l #"\t")]
                        :when (and (= m "after") (= d "oxygene") (not= o "no-block"))]
                    [[t s th] o]))
      rows (for [l (line-seq (io/reader after-f)) :when (not (str/blank? l))
                 :let [r (json/parse-string l true)
                       k [(:task r) (str (:seed r)) (if (:think r) "on" "off")]]
                 :when (m5 k)
                 :let [b (first-block (:content r))] :when b]
             (let [n (str/join "_" k)]
               (spit (str out "/" n ".pas") b)
               (spit (str out "/" n ".expected") (:expected_stdout (tasks (:task r))))
               (str n "\t" (m5 k))))]
  (.mkdirs (io/file out))
  (let [rs (doall rows)]
    (spit (str out "/../m5-expected.tsv") (str (str/join "\n" rs) "\n"))
    (binding [*out* *err*] (println (count rs) "answers written"))))
