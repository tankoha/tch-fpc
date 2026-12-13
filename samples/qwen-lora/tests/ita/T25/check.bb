;; ITa driver of T25 (written by the harness owner; agents run it through
;; tests/ita/T25-run.sh, they do not change it).
;; Usage: bb check.bb PRECOND T22_SUMMARY M5_EXPECTED M5_TSV OLD_PLAIN NEW_PLAIN OLD_LEAK NEW_LEAK T24_EXPECTED T20_SUMMARY
;; PRECOND: "HOSTVER FLATPAKVER" (e.g. "10.0.16 10.0.15").
;; Prints one line per case: case<TAB>value<TAB>limit<TAB>note.
(require '[clojure.java.io :as io] '[clojure.string :as str])
(defn emit [c v lim note] (println (str c "\t" v "\t" lim "\t" note)))
(defn text [f] (if (.exists (io/file f)) (slurp f) ""))
(defn lines [f] (remove str/blank? (str/split-lines (text f))))
(defn rows [f]
  (for [l (lines f) :let [c (str/split l #"\t" -1)]]
    {:name (str/replace (.getName (io/file (first c))) #"\.(pas|dpr)$" "")
     :dialect (nth c 1 "") :outcome (nth c 3 "") :line (str/join "\t" (cons (.getName (io/file (first c))) (rest c)))}))
(defn ng [f] (count (filter #(= "NG" (second (str/split % #"\t"))) (lines f))))
(defn ok [f] (count (filter #(= "OK" (second (str/split % #"\t"))) (lines f))))
(defn ver [s] (mapv parse-long (str/split s #"\.")))
(defn fpc-lines [f] (vec (map :line (remove #(= "oxygene" (:dialect %)) (rows f)))))
(defn diff [a b] (+ (count (remove true? (map = a b))) (Math/abs (- (count a) (count b))) (if (empty? a) 1 0)))
(let [[pre t22-f m5exp-f m5-f oldp-f newp-f oldl-f newl-f t24exp-f t20-f] *command-line-args*
      [hv fv] (str/split (str/trim pre) #"\s+")
      pre-ok (try (let [[ha hb hc] (ver hv) [fa fb fc] (ver fv)] (and (= ha fa) (= hb fb) (> hc fc)))
                  (catch Exception _ false))
      m5exp (into {} (for [l (lines m5exp-f)] (str/split l #"\t")))
      got (into {} (map (juxt :name :outcome)) (rows m5-f))
      bad3 (filter (fn [[n o]] (not= o (got n))) m5exp)
      t24 (for [l (lines t24exp-f)] (str/split l #"\t"))
      got6 (into {} (map (juxt :name :outcome)) (rows newl-f))
      bad6 (+ (count (remove (fn [[n _ w]] (= w (got6 n))) t24)) (Math/abs (- (count got6) (count t24))))]
  (emit "ITa-T25-001" (if pre-ok 0 1) 0 (str "host " hv ", flatpak " fv))
  (emit "ITa-T25-002" (if (= 6 (ok t22-f)) (ng t22-f) (max 1 (ng t22-f))) 0 (str (ok t22-f) " OK of 6"))
  (emit "ITa-T25-003" (+ (count bad3) (if (empty? m5exp) 1 0)) 0
        (str (count m5exp) " answers; " (str/join ", " (map (fn [[n o]] (str n " " o "->" (got n))) (take 5 bad3)))))
  (emit "ITa-T25-004" (diff (fpc-lines oldp-f) (fpc-lines newp-f)) 0 (str (count (fpc-lines newp-f)) " FPC lines"))
  (emit "ITa-T25-005" (diff (fpc-lines oldl-f) (fpc-lines newl-f)) 0 (str (count (fpc-lines newl-f)) " FPC lines"))
  (emit "ITa-T25-006" bad6 0 (str (count got6) " files"))
  (emit "ITa-T25-007" (if (= 5 (ok t20-f)) (ng t20-f) (max 1 (ng t20-f))) 0 (str (ok t20-f) " OK of 5")))
