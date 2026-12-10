;; ITa driver of T24 (written by the harness owner; agents run it through
;; tests/ita/T24-run.sh, they do not change it).
;; Usage: bb check.bb EXPECTED BASE_TSV NEW_TSV LEAK_TSV CODES HELP_TXT TWICE_RC T19_SUMMARY T20_SUMMARY HOME
;; CODES: "leakdir RC leakok RC plaindir RC"
;; Prints one line per case: case<TAB>value<TAB>limit<TAB>note.
(require '[clojure.java.io :as io] '[clojure.string :as str])
(defn emit [c v lim note] (println (str c "\t" v "\t" lim "\t" note)))
(defn text [f] (if (.exists (io/file f)) (slurp f) ""))
(defn lines [f] (remove str/blank? (str/split-lines (text f))))
(defn rows [f]
  (for [l (lines f) :let [c (str/split l #"\t" -1)]]
    {:name (str/replace (.getName (io/file (first c))) #"\.(pas|dpr)$" "")
     :outcome (nth c 3 "") :detail (nth c 4 "") :line l}))
(defn ng [f] (count (filter #(= "NG" (second (str/split % #"\t"))) (lines f))))
(defn ok [f] (count (filter #(= "OK" (second (str/split % #"\t"))) (lines f))))
(let [[exp-f base-f new-f leak-f codes help-f twice-rc t19-f t20-f home] *command-line-args*
      exp (for [l (lines exp-f)] (str/split l #"\t"))
      base (vec (lines base-f)) new (vec (lines new-f))
      diff1 (+ (count (remove true? (map = base new))) (Math/abs (- (count base) (count new)))
               (if (empty? base) 1 0))
      got (into {} (map (juxt :name :outcome)) (rows leak-f))
      bad2 (+ (count (remove (fn [[n _ w]] (= w (got n))) exp))
              (Math/abs (- (count got) (count exp))))
      bad3 (count (filter #(and (= "leak" (:outcome %))
                                (not (and (re-matches #"[1-9][0-9]*" (:detail %)))))
                          (rows leak-f)))
      cm (apply hash-map (str/split (str/trim codes) #"\s+"))
      bad4 (+ (if (= "1" (cm "leakdir")) 0 1) (if (= "0" (cm "leakok")) 0 1) (if (= "1" (cm "plaindir")) 0 1))
      bad5 (count (filter #(let [d (:detail %)]
                             (or (re-find #"(?i)heaptrc|unfreed|heap dump" d) (str/includes? d "/")
                                 (str/includes? d home)))
                          (concat (rows leak-f) (rows new-f))))
      bad6 (+ (if (str/includes? (text help-f) "[--leak-check]") 0 1) (if (= "1" twice-rc) 0 1))]
  (emit "ITa-T24-001" diff1 0 (format "without --leak-check: lines differing from the filter before T24 (%d / %d lines)" (count base) (count new)))
  (emit "ITa-T24-002" bad2 0 (format "with --leak-check: %d files, outcome as planted (count of mismatches)" (count exp)))
  (emit "ITa-T24-003" bad3 0 "leak lines whose detail is not a positive decimal count")
  (emit "ITa-T24-004" bad4 0 (str "wrong exit codes (expected leakdir 1, leakok 0, plaindir 1; got " (str/trim codes) ")"))
  (emit "ITa-T24-005" bad5 0 "details with report text or a path (count of lines)")
  (emit "ITa-T24-006" bad6 0 (str "--help without [--leak-check], or --leak-check twice not accepted (exit " twice-rc ", 1 expected: the directory has planted faults)"))
  (emit "ITa-T24-007" (if (= (ok t19-f) 6) (ng t19-f) (max 1 (ng t19-f))) 0 "the T19 ITa with this src/: NG cases (6 OK expected)")
  (emit "ITa-T24-008" (if (= (ok t20-f) 5) (ng t20-f) (max 1 (ng t20-f))) 0 "the T20 ITa with this src/: NG cases (5 OK expected)"))
