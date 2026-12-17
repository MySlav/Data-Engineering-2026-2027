# Exercise 11 – Data normalization, clipping, scrubbing and binning

Related to the Week 12 videos: linear and z-score scaling, log scaling and choosing a normalization method, clipping, scrubbing and binning.
Duration: 90 minutes. Environment: [Jupyter pod](../environment/README.md).

The exercise starts with the **terms**: *data standardization* (how a value is written – Week 11), *data normalization* (the scale of a number – Week 12),
*discretization* (binning) and *database normalization* (tables – Week 3) are four different things, and the exam expects you to keep them apart.

## After this exercise you will be able to

* tell data standardization, data normalization (feature scaling), discretization and database normalization apart,
* explain why errors must be scrubbed **before** scaling, and tell an error from a real extreme value,
* apply linear (min-max), z-score and log scaling, check the result, and explain when each one fits the distribution,
* avoid the typical traps: one outlier squeezing min-max, a constant column giving `NaN`, `ln(0) = -inf`, new data outside the learned range,
* clip extreme values and judge when clipping destroys important information,
* bin a feature with equal-width, equal-frequency and custom bins, and notice rows that silently fall out of the bins,
* explain why distance-based algorithms (KNN, k-means, SVM, PCA) need scaled features and trees do not,
* choose a method for a given feature and justify the choice.

## Folder contents

| File / folder | Description |
|---|---|
| `EX_11_Normalization_Clipping_Binning.ipynb` | notebook with theory, demo code, tasks and 🔮 / 🔍 questions |
| `checks.py` | task and answer checks the notebook calls (no need to open or change it) |
| `data/cars.csv` | technical data and prices of cars (the same file as in Exercise 5) |

## How to start

1. Pull the news (`git pull`) – see the [main README](../README.md#before-every-lab-pull-the-news).
2. Open `EX_11_Normalization_Clipping_Binning.ipynb` and save it right away as **`EX_11_my_work.ipynb`** (File → Save Notebook As…).
3. Run the cells of section 0 – they load the libraries, the checks and the data.
4. Run the cells in order. The notebook marks:
   * 📖 theory,
   * ▶️ demo,
   * 🧩 task – replace `...` with your code,
   * ✅ check – prints ✅ or explains what is wrong,
   * 🔮 predict / 🔍 choose – write your answer into `checks.answer("…", "")` **before** you run the demo below it,
   * ✏️ answer in a markdown cell; *(exam style)* marks the kind of question the exam asks.

## Sections

| # | Section | ≈ min |
|---|---|---|
| 0 | Setup | 3 |
| 1 | Terms first: standardization ≠ normalization ≠ normalization | 5 |
| 2 | Scrub before you scale | 4 |
| 3 | Linear (min-max) scaling | 8 |
| 4 | Z-score scaling | 6 |
| 5 | Log scaling | 6 |
| 6 | Clipping | 5 |
| 7 | Binning (discretization) | 10 |
| 8 | Why scaling matters for distance-based algorithms | 4 |
| 9 | Which method, and why? | 5 |
| 10 | Before the homework | 2 |

Whatever you don't finish in class, finish at home. The notebook is not submitted or graded – the check cells tell you whether each step is right.
The graded Week 12 assignment is on Moodle; section 10 of the notebook has tips for it.

## Check yourself – exam-style questions

After this exercise you should be able to answer these in a few sentences:

1. What is the difference between data standardization and data normalization? Give an example of each. What is database normalization, and why is it unrelated?
2. When is linear (min-max) scaling a good choice? Why is it a poor choice for a feature like net worth or car prices?
3. What does a z-score of −1.5 mean? Why does one wrong value change every z-score in the column?
4. When would you choose log scaling instead of z-score scaling? What must you check before you take a logarithm, and what do you do with zeros?
5. What does clipping do to the values above the cap? Give an example where clipping would destroy important information.
6. A feature has a few extreme values. How do you decide whether to scrub them, clip them or keep them?
7. Equal-width or equal-frequency binning for a right-skewed feature? What happens if you use the other one?
8. Why do KNN and k-means need scaled features, while a decision tree does not?
9. Why must scaling parameters (min, max, mean, standard deviation) and bin edges be learned on the training data and stored with the pipeline?
   What happens to min-max values when new data falls outside the old range?
10. Name the binning techniques from the lectures and the kind of data or problem each one suits.

## Data source

* Cars – [Kaggle: Car Features and MSRP](https://www.kaggle.com/datasets/CooperUnion/cardataset), CooperUnion
