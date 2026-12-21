# Prompt log

The prompts that produced the final page, in the order they were given. Sections 1 to 3 are your original text, unedited, copied from the files you attached. Section 4 is the later follow-up requests, quoted as you wrote them where the exact wording was available in this conversation. Your earliest chat messages (the first Step 1 and build prompts as typed) were summarized when the conversation was compacted, so they appear here only as the attached files above.

## 1. Project instructions and Step 1 (find two datasets)

~~~~text
You will build one interactive HTML activity that teaches a reader how to select a predictive model, using two datasets you find yourself. One dataset poses a regression problem (numeric output). The other poses a classification problem (binary categorical output).

For each task, your activity does three things:

Describe. Explore the descriptive features of the data.
Select. Compare model candidates using data partitioning and cross-validation, benchmarking expected in-sample error against expected out-of-sample error to identify the optimal model structure.
Tune and regularize. Apply model tuning or regularization to each model, wherever the model allows it, and test whether it improves expected out-of-sample performance.
The activity should read like the interactive labs used in class. A classmate who has never seen your data should be able to work through it and reach your conclusions by moving the controls.

Learning goals
Frame a business question as the supervised learning problem: output, inputs, hypothesis set, and error measure.
Partition data and explain what each partition is used for.
Rank model candidates of different complexity and explain the ranking in terms of bias and variance.
Distinguish a model that fits the training data from a model that generalizes.
Tune a model or its regularization parameter and judge honestly whether it helped.
Teach yourself a model that was not covered in class, the spline, and benchmark it against the models you know.
Communicate all of the above through interaction, so the reader discovers the result instead of being told it.
Deliverables and ground rules
You submit five items. The HTML activity is the graded centerpiece; the other four make it reproducible and public.

Deliverable	What it is	Format
Dataset proposal	Both datasets, their sources, the output and inputs for each task, and your model candidates for each task	One page, submitted for approval before you build
Interactive activity	One self-contained page covering both tasks	A single .html file with its own CSS and JavaScript
Replication scripts	Code that reproduces every number shown in the activity	One R script and one Python script
Published site	Your GitHub repository and the live GitHub Pages address of the activity (Step 7)	Two links
Data and codebook	The cleaned data files and a record of every cleaning step	.csv files plus a short codebook
Ground rules
One file, no server. The activity must open by double-clicking the file. Embed the data in the page. Do not link to a separate script or require an internet connection for the page to work.
Live computation. Models are estimated in the browser when the reader moves a control. A page of pre-rendered images is not an interactive activity.
Reproducible. Every random step uses a seed the reader can see and change. The same seed must give the same partition and the same errors every time.
Verified. The numbers in your page must match your replication scripts at the default settings. Step 6 explains the acceptance tests.
Recommended AI assistant: Claude. Use Claude to write the HTML, CSS, JavaScript, and replication scripts; Step 6 gives recommended prompts. You are responsible for every number and every sentence. Keep a log of the prompts that produced your final page and submit it with the codebook.
Original data. Do not use a dataset from the class repository or one used in a class lab. Do not use standard teaching datasets such as Titanic, iris, mtcars, or Boston housing.
Course notation. Write the cost function as C(β), the coefficient vector as β, and the regularization parameter as λ. Always write “expected in-sample error” and “expected out-of-sample error.”
Step 1: Find two datasets
Find one dataset for a regression problem and one for a classification problem, and get both approved before you build anything. Start from a question someone would pay to have answered, then look for data. Do not start from a file and invent a question for it.

Requirements for each dataset
Requirement	Regression task	Classification task
Output variable	Numeric and continuous, such as a price, a quantity, or a duration	Binary categorical, coded 0/1, such as default / no default
Sample size	At least 300 usable rows	At least 300 usable rows
Inputs	At least 3 candidate inputs, at least 2 of them numeric	At least 3 candidate inputs, at least 2 of them numeric
Signal	At least one input visibly related to the output in a scatter plot	The less common class is at least 20% of the rows
Provenance	Public source with a URL, a stated collection method, and a variable dictionary	Same
You may take both tasks from one source only if the two outputs are different variables. Do not create the binary output by cutting your regression output at a threshold.

Where to look
Government open-data portals, statistical agencies, research-data repositories, and data published alongside academic papers are the most reliable sources. Competition and community sites are acceptable when the original source is documented. Whatever you use, you must be able to say who collected it, when, and how.

Do this
Write one sentence per task stating the prediction problem: “Predict output from inputs in order to decision it informs.”
Download the raw data and save an untouched copy.
Record every cleaning step in your codebook as you go: rows dropped and why, variables renamed, missing values handled, categories recoded.
Submit the dataset proposal. Wait for approval before starting Step 2.
Gotcha
An input that would not be known at the moment of prediction is leakage. A loan's “amount recovered after default” cannot be used to predict default. Remove any such variable now and say so in the codebook.
~~~~

## 2. Build prompts, Steps 2 to 6

~~~~text
Step 2: Explore the descriptive features of the data
Each task opens with a descriptive section that lets the reader see the data before any model appears. Its job is to motivate your model candidates: the reader should finish it already suspecting which inputs matter and whether the relationship is linear.

Required for both tasks
Data card. Source, date collected, number of rows and columns, and what one row represents.
Variable table. Each variable's name, type (numeric or categorical), units, and a one-line definition.
Distribution explorer. A control that selects a variable and draws its distribution: a histogram for numeric variables, a bar chart for categorical variables. Show the mean, median, standard deviation, minimum, and maximum beside it.
Correlation matrix. All numeric variables, including the output, shown as a color-coded grid with the values printed in the cells.
Show example
A distribution panel with a control, a histogram, and summary statistics
Required for the regression task
Input-versus-output scatter. A control that selects the input on the horizontal axis, with the output on the vertical axis.
An option to color the points by a categorical variable.
Key input. State which numeric input has the highest correlation with the output in absolute value, and mark it in the correlation matrix. The two bivariate segments of the regression task in Step 3 use this one input.
Required for the classification task
Class balance. The count and share of each class.
Distributions by class. For a selected numeric input, overlaid histograms or side-by-side box plots split by the output class.
Two-input scatter. Two selected numeric inputs on the axes, with points colored by class, so the reader can see whether a boundary could separate them.
Think about it
Before moving on, check that your descriptive section lets a reader answer these questions.

Which input appears most strongly related to the output? Is the relationship a straight line?
Are any two inputs so highly correlated that they carry nearly the same information?
Are there outliers? Would a single observation change a fitted line noticeably?
For classification: if you predicted the more common class for every row, what accuracy would you get? Any model must beat that number.
Step 3: Set up the model candidates
The two tasks are set up differently. The regression task has four segments: the optimal polynomial in the single most highly correlated input, a spline in that same input, a linear multivariate model, and one multivariate model of your choice from the techniques that handle both classification and numeric prediction. The classification task compares four models fixed by family: the linear probability model, the logit model, the probit model, and one multi-class technique.

Rules for the candidates
All candidates for a task predict the same output from the same cleaned data.
Each candidate is written out in the activity with the output variable named: as an equation where it has one, as a decision rule where it does not.
Each candidate needs a one-sentence justification that refers to something the reader saw in Step 2.
Regression task
The regression task has four segments. The first two are bivariate: one output and one input, the key input from Step 2. The last two are multivariate. Every model in every segment is benchmarked both in-sample and out-of-sample in Step 4.

Segment	Models	Inputs	Question it answers
1. Optimal polynomial	Polynomials of degree 1 to 4, estimated by linear regression	Key input only	How much curvature does the relationship need?
2. Spline comparison	One spline	Key input only	Does a spline predict better than the optimal polynomial?
3. Linear multivariate	One linear regression with no nonlinear transformations	All of your chosen inputs	How much do the other inputs add?
4. Model of your choice	One technique from the classification tools that also predicts a numeric output	The same inputs as segment 3	Does a more flexible technique beat linear regression?
Segment 1: the optimal polynomial. Propose four polynomial models in the key input x. Step 4 selects the optimal degree. Polynomial terms stop at degree 4. Because there is one input, all four fitted curves can be drawn over one scatter plot.

Candidate	Model	Parameters
Degree 1	y = β0 + β1x	2
Degree 2	Adds β2x²	3
Degree 3	Adds β3x³	4
Degree 4	Adds β4x⁴	5
Segment 2: the spline comparison. Benchmark the optimal polynomial against a spline in the same single input. This comparison is bivariate only; do not use a spline in the multivariate segments. Splines were not covered in class. Learning what one is, well enough to explain it to a classmate, is part of this project; the next section tells you what to learn.

Segment 3: the linear multivariate model. Estimate one linear regression of the output on all of your chosen inputs, at least three, with no nonlinear transformations: no polynomial terms, no logarithms, no interactions. A categorical input enters as a set of indicator variables, which is not a nonlinear transformation. Write out the equation and state the number of estimated parameters.

Segment 4: a model of your choice. Several of the techniques introduced for classification can also predict a numeric output. Choose one of them and apply it to the same inputs as segment 3:

a neural network;
a support vector machine;
a tree-based model: a regression tree (CART), bagging, a random forest, or a boosting method;
k-nearest neighbors.
Naive Bayes, the logit model, and the probit model are not options, because they predict classes only. Explain to the reader how your technique turns its inputs into a numeric prediction; a regression tree, for example, predicts the average output of the training rows in the same leaf. State its tuning setting and fix a default value for Step 4. The technique does not have to match the one you choose for M4 in the classification task. As with M4, it must be estimated live in the browser from the page’s seed and matched by your replication scripts; a regression tree and k-nearest neighbors are the most practical to build and verify.

What you need to learn about splines
A polynomial is one curve for the whole range of x, so bending it to fit one region changes it everywhere. A spline instead joins several low-degree polynomial pieces end to end. The points where the pieces meet are called knots, and the pieces are constrained to meet smoothly, so the fitted curve has no jumps or kinks. More knots give a more flexible curve.

Use a natural cubic regression spline:

Each piece is a cubic, and the curve is a straight line beyond the smallest and largest training values of x.
Place the interior knots at evenly spaced quantiles of the training values of x. The default is 3 interior knots, at the quartiles.
It is estimated by least squares, exactly like the polynomials. Only the features built from x are different.
With 3 interior knots it has 5 estimated parameters, the same number as the degree-4 polynomial, which makes the comparison a fair one.
Your activity must explain, in your own words, what a spline is, what a knot is, and what controls the spline's flexibility. Start by having Claude teach you:

Learning prompt. Splines.
Copy
Context: I am a business analytics student. I know linear regression, polynomial regression, the bias-variance tradeoff, cross-validation, and ridge and lasso regularization. I have never seen a spline.
Ask: Teach me what a regression spline is, building on polynomial regression. Cover knots, why the pieces join smoothly, what "natural cubic" means, how the number of knots controls flexibility, and how a smoothing spline relates to the regularization I already know. Then quiz me with five questions, one at a time, and correct my answers.
Constraints: Words and simple equations first. No code until I ask for it.
Verify: Finish by asking me to explain a spline in three sentences, and tell me what I got wrong.
A penalized smoothing spline is acceptable in place of the regression spline with approval, but it is harder to make the page and the replication scripts agree.

Classification task
The four candidates are fixed by model family. All four use the same input variables, so differences in error come from the model and not from the data it was given.

Candidate	Model	How it produces a prediction
M1	Linear probability model (LPM)	Linear regression on the 0/1 output; the fitted value is read as a probability
M2	Logit model	The signal passed through the logistic function θ
M3	Probit model	The signal passed through the standard normal cdf
M4	One multi-class technique of your choice	Depends on the technique
M1, M2, and M3 share one signal: the same inputs and the same transformations in all three. Convert each predicted probability to a predicted class with the 50% threshold by default.

Choose M4 from the techniques introduced in the out-of-class multi-class tools activity: k-nearest neighbors, naive Bayes, a support vector machine, a neural network, or one of the tree-based and ensemble models: CART, bagging, a random forest, or any of the boosting methods from the Trees and Ensembles Lab: AdaBoost, gradient boosting, or XGBoost. Use exactly one. State its tuning setting (for example the number of neighbors, the tree depth, or the network architecture) and fix a default value for Step 4.

Your choice of M4 must be estimated live in the browser and matched by your replication scripts. k-nearest neighbors, naive Bayes, and CART are the most practical to build and verify in a single page. Support vector machines, neural networks, and ensembles are acceptable but take more work, and any technique that uses random numbers must run from the page's seed.

The LPM can return fitted values below 0 or above 1. Show the reader how many of its predictions fall outside that range before applying the threshold.

Show example
The LPM and its fitted values outside 0 to 1
Show example
Logit and probit side by side
Show example
Tree-based and ensemble models compared on one task
Gotcha
A categorical input stored as a number is still categorical. Decide deliberately whether each coded variable enters as numeric or as a set of categories, and tell the reader which you chose and why.

Checkpoint
Before moving on, the activity should display a table for each task listing the candidates, their equations or decision rules, and their parameter counts or tuning settings.

Step 4: Partition, cross-validate, and benchmark
Select the optimal model structure by cross-validation on the training partition, then report its expected out-of-sample error on a holdout partition the selection never touched. Follow the same procedure for both tasks.

Procedure
Partition. Set a seed and split the rows at random into a training partition (70%) and a holdout partition (30%). Confirm the two row counts sum to the total.
Cross-validate. Split the training partition into K folds, with K = 5 as the default. For each candidate, estimate the model K times, each time leaving one fold out and computing the error on that fold. Average the K errors to get the candidate's cross-validated error.
Benchmark in-sample. Estimate each candidate on the full training partition and compute its expected in-sample error.
Select. Choose the candidate with the lowest cross-validated error. If two candidates are nearly tied, prefer the simpler one and say so.
Benchmark out-of-sample. Compute each candidate's error on the holdout partition. Report the selected candidate's holdout error as your estimate of expected out-of-sample error.
Stress-test. Change the seed several times. Note whether the ranking of the candidates changes.
For the regression task, apply the procedure to all four segments on one partition and one set of folds, so that every model is benchmarked in-sample and out-of-sample on the same rows. In segment 1 the candidates are the four polynomial degrees, and cross-validation selects the optimal degree. Segments 2, 3, and 4 each add one model to the table. Then compare across segments: the optimal polynomial against the spline, the linear multivariate model against the optimal polynomial, and your segment 4 model against the linear multivariate model. State which model you would use and why.

Error measures
Task	Primary measure (used for selection)	Also report
Regression	An error metric you choose and justify, such as RMSE, MSE, or MAE	None required
Classification	Accuracy at the 50% threshold, and area under the ROC curve (AUC), both out-of-sample	Confusion matrix, sensitivity, specificity, and the ROC curve of each model
Choosing the regression metric is your decision. Before showing any results, state which metric benchmarks your regression models and why. Consider the units the metric is reported in, how heavily it punishes a few large errors compared with many small ones, and what a reader in your business setting would find easiest to interpret. Use that one metric for every regression model in all four segments, in-sample and out-of-sample, so the numbers are comparable.

Validate the classification task two ways, both out-of-sample:

Accuracy at the 50% threshold. The share of rows classified correctly when a predicted probability of 50% or more is called a 1. Read it from each model's confusion matrix.
ROC analysis and AUC. Each model's ROC curve plots the true positive rate against the false positive rate across every possible threshold. The AUC summarizes the curve in one number: 0.5 is no better than guessing and 1 is perfect separation. For M4, trace the curve from its predicted probability or score.
Report both measures for all four models as cross-validated values and on the holdout partition, and overlay the four holdout ROC curves on one plot. Select the model with the highest cross-validated accuracy, then state whether AUC ranks the models the same way. If the two disagree, explain why: accuracy judges one threshold and AUC judges all of them.

Diagnostic tools for the classification task
Accuracy and AUC are summaries. The activity must also show the diagnostics they come from, for every model, computed on the holdout partition:

Confusion matrix. The two-by-two table of predicted class against actual class at the 50% threshold, with the true negatives, false positives, false negatives, and true positives labeled and the row and column totals shown. Print accuracy, sensitivity, and specificity beside it, and let the reader switch among the four models.
ROC curves. One plot with the holdout ROC curves of all four models overlaid, the diagonal line of a random ranking for reference, each model's AUC in the legend, and a marker on each curve at the 50% threshold.
Threshold slider. Moving it updates the confusion matrix and moves the markers along the curves, so the reader sees how the two diagnostics are connected.
Show example
A confusion matrix with the metrics derived from it
Show example
A confusion matrix tied to a point on the ROC curve
Show example
ROC curves of two models overlaid, with AUC
Benchmark table
Each task must display this table, updating live as the reader changes the seed, the split, or K:

Candidate	Parameters	Expected in-sample error	Cross-validated error	Holdout error
Degree 1				
Degree 2				
Degree 3				
Degree 4				
Spline				
Multivariate, linear				
Multivariate, model of your choice				
The rows above are for the regression task; the classification table has rows M1 through M4. Highlight the selected candidate. For segment 1 of the regression task, plot the three error columns against polynomial degree so the reader can see in-sample error fall while out-of-sample error turns back up. Then show the optimal polynomial, the spline, and the two multivariate models side by side as grouped bars. The classification candidates are different model families, not steps on a complexity ladder, so show their three errors as grouped bars by model. In the Parameters column, list M4's tuning setting. The classification table reports both accuracy and AUC in-sample, cross-validated, and on the holdout partition.

Show example
Four candidates, one partition, and a live benchmark table
Show example
K-fold cross-validation with a fold control
Required displays for the bivariate regression models
Segments 1 and 2 have one input, so both the data and the search for the best coefficients can be drawn. Show both.

Scatter plots. The output against the key input, with training rows as blue dots and holdout rows as red triangles, each polynomial's fitted curve, and the spline's fitted curve with its knots marked. The first example in this step shows the layout.
Parameter space search diagram. A map of the cost C(β) over the model's coefficients, with the search for its minimum drawn on it. For the degree-1 model the parameter space is the plane of the intercept β0 and the slope β1: draw the level curves of the cost, mark the least-squares solution, and draw the path a gradient descent search takes from a starting guess the reader can set, with a control for the learning rate η. For the optimal polynomial, which may have more than two coefficients, draw the same map over two coefficients you choose, hold the others at their estimates, and tell the reader which two you chose.
Regularization constraints on the search. On the same map, draw the region the penalty confines the coefficients to at the current λ: a circle for ridge and a diamond for lasso. Mark the regularized solution where the cost's level curves first touch that region. As the reader raises λ, the region shrinks and the solution travels from the unregularized solution toward zero. This display belongs with the Step 5 panel for the bivariate models.
Standardize the input before drawing the map. On raw units the cost surface is usually a valley too narrow to read.

Show example
A scatter plot, a cost trace, and the search drawn on the cost surface
Show example
A regularization constraint region on the parameter space
Required interactions
A seed field and a re-partition button. The lock-seed checkbox starts unchecked.
A control for the training share, from 50% to 90%.
A control for K, including K = n for leave-one-out when the data are small enough to compute it quickly.
A plot of the partition: blue dots for training rows, red triangles for holdout rows.
Checkboxes to overlay each polynomial's fitted curve and the spline's fitted curve (regression) or each model's decision boundary on two chosen inputs (classification).
For the two multivariate regression models, a plot of predicted against actual values with training and holdout rows marked.
For the regression task, a control for the spline's number of interior knots, from 1 to 5, with the knot positions marked on the scatter plot.
A “Restore defaults” link on every panel.
Gotcha
The holdout partition is only an honest estimate if it played no part in choosing the model. The moment you pick the candidate with the lowest holdout error, that error is optimistic. Select on cross-validated error; use the holdout to report.

Think about it
Expected in-sample error falls with every added parameter. Why does that not make the most complex candidate the best one?
When you re-partition, which candidates' errors move the most? What does that say about their variance?
How does the cross-validated error change as K goes from 3 to 10 to n? What is the cost of a larger K?
Step 5: Tune or regularize each model
For every model you benchmarked in Step 4, in both tasks, try to lower its expected out-of-sample error by model tuning or regularization, wherever the model allows it. Not every model has something to adjust. When one does not, say so in the activity and explain why.

What applies to each model
Task	Model	Tuning or regularization to try
Regression	Optimal polynomial	The degree was already tuned in Step 4. Apply a ridge and a lasso penalty to its coefficients.
Regression	Spline	Tune the number of interior knots. A smoothing penalty is an alternative if you used a smoothing spline.
Regression	Linear multivariate	Ridge and lasso penalties. Lasso can also remove inputs.
Regression	Model of your choice (segment 4)	Its own complexity control, listed in the second table below. The same controls apply when the technique predicts a numeric output.
Classification	Linear probability model	Ridge and lasso penalties.
Classification	Logit model	Ridge and lasso penalties added to the cross-entropy error.
Classification	Probit model	Ridge and lasso penalties if your tools support them. If they do not, say so.
Classification	M4	Its own complexity control, listed in the second table below.
Regularizing a model with coefficients
Regularization adds a penalty on the size of the coefficients to the cost function. With the ridge (L2) penalty, the regularized cost is:

Cλ(β) = C(β) + λ 
k
Σ
j = 1
 βj2
The lasso (L1) penalty replaces the squared coefficients with their absolute values. C(β) is the mean squared error for the regression models and the linear probability model, and the cross-entropy error for the logit model. The intercept is not penalized.

Standardize the inputs using the mean and standard deviation of the training partition only. Apply those same values to the holdout partition.
Set a grid of λ values starting at λ = 0, which reproduces the unregularized model from Step 4.
Tune λ by cross-validation on the training partition, using the same folds as Step 4. Do this once for ridge and once for lasso.
Re-estimate the model on the full training partition at each tuned λ.
Compare on the holdout partition: unregularized, ridge at its tuned λ, and lasso at its tuned λ.
Tuning a model through its own control
The spline, the segment 4 regression model, and M4 are adjusted through a tuning setting instead of a coefficient penalty. Tune it by the same cross-validation procedure: try a grid of values on the training folds, pick the value with the lowest cross-validated error, re-estimate on the full training partition, and compare with the default setting on the holdout partition. For the spline, the setting is the number of interior knots. For the segment 4 regression model and for M4, use the control for your technique:

Technique	Control to tune	More regularization means
k-nearest neighbors	Number of neighbors	More neighbors
Naive Bayes	Laplace correction	A larger correction
Support vector machine	Cost of a margin violation	A lower cost and a wider margin
Neural network	Weight decay λ	A larger λ
CART	Tree depth or minimum rows per leaf	A shallower tree
Bagging	Depth of each tree	Shallower trees
Random forest	Depth of each tree; inputs tried per split	Shallower trees or fewer inputs per split
Boosting (AdaBoost, gradient boosting, or XGBoost)	Depth of each tree; number of boosting rounds; learning rate	Shallower trees, fewer rounds, or a lower learning rate
Required displays
Error against the tuning value. For each model you tune or regularize, expected in-sample error in blue and cross-validated error in red, plotted against λ or the tuning setting, with a vertical line at the tuned value.
Coefficient paths. For each penalized model, each coefficient plotted against λ, so the reader sees ridge shrink coefficients toward zero and lasso set some exactly to zero.
The constraint region on the parameter space map for the bivariate regression models, as described in Step 4.
A slider for λ or the tuning setting that moves the fitted curve, the predictions, or the decision boundary and updates the errors live.
A ridge / lasso toggle for the penalized models. An elastic-net mixing control is optional.
A model selector so one panel per task serves all of that task's models.
A summary table per task, with one row for every model from Step 4:
Model	What was tuned or regularized	Tuned value	Holdout error before	Holdout error after	Improved?
Where a model could not be tuned or regularized, write “not applicable” in its row with a one-line reason. For the classification task, report both accuracy and AUC before and after. After tuning, state whether the ranking of the models from Step 4 changed.

Show example
A penalty slider, error against the penalty, and coefficient paths
Gotcha
Tuning and regularization are not guaranteed to help. If a model is already simple, the tuned λ may be close to zero and the holdout error may not move. That is a legitimate finding. Report it and explain it; do not search for a seed that makes the tuned model look better.

Think about it
As λ grows, expected in-sample error must rise. Why can expected out-of-sample error fall anyway?
Why must the inputs be standardized before the penalty is applied?
Which model gained the most from tuning or regularization, and which gained nothing? Does the number of parameters explain the difference?
Which coefficients did lasso remove first? Does that match what you saw in the correlation matrix?
Step 6: Assemble the interactive HTML activity
The finished page has ten numbered Parts, 0 through 9: an introduction, four Parts per task, and a closing comparison. Build the regression task first, verify it, then repeat the pattern for classification.

Page structure
Part	Content
0	Introduction: the two prediction problems, why they matter, and how to use the page
1	Regression: the data and its descriptive features (Step 2)
2	Regression: the models in the four segments (Step 3)
3	Regression: partitioning, cross-validation, and the benchmark table (Step 4)
4	Regression: tuning or regularizing each model (Step 5)
5–8	Classification: the same four Parts in the same order
9	Closing: what the two tasks had in common, what differed, and your recommendation for each problem
End the page with the full R and Python replication scripts in collapsed sections.

Explanatory text
Open each Part from 1 to 8 with a short explanation: what the panel shows, which controls to move, and what to look for. Keep the prose code-agnostic. Explain concepts in words and equations; code appears only in the replication scripts at the end. Your activity does not need Do this, Checkpoint, or Think about it blocks.

Recommended prompts for Claude
Build the page with Claude one panel at a time, in the order below, and test each panel before requesting the next. Each prompt has four parts: context, ask, constraints, and verify. Replace the bracketed text with your own details. Attach your cleaned data file and codebook to the first prompt, and keep every prompt you send in your prompt log.
~~~~

## 3. Page text for Parts 0 to 9 (placed verbatim at the top of each Part)

~~~~text
Part 0 — Introduction

This activity explores how predictive models can be used to solve two weather-related problems: predicting sea-surface temperature at Scripps Pier and predicting whether a sunset in San Diego will produce an afterglow. Throughout the activity, we will explore the data, compare different model structures, and investigate whether tuning or regularization improves predictive performance.

Use the interactive controls throughout each section to experiment with different settings and observe how the models and their errors change. The goal is not necessarily to find the model that fits the observed data best, but rather the model that generalizes best to unseen observations.

Part 1 — Regression: The Data and Its Descriptive Features

Before building a predictive model, it is important to understand the data and the relationships between the input and output variables. In this section, we explore the distribution of sea-surface temperature and the atmospheric conditions that may influence it.

Use the dropdown menus to explore individual variables, adjust histogram bins, and examine correlations. Select different inputs in the scatter plot and toggle the straight-line fit to investigate whether the relationships appear linear or nonlinear. Consider which variables may have the greatest predictive value.

Part 2 — Regression: Model Candidates

In this section, we introduce four approaches to predicting sea-surface temperature: polynomial regression, natural cubic splines, multivariate linear regression, and regression trees. Each approach differs in its flexibility and ability to capture relationships within the data.

As you explore these models, consider how increasing model complexity might improve the fit to the training data while potentially reducing the model's ability to generalize. Pay particular attention to how splines differ from polynomials in their ability to capture nonlinear relationships.

Part 3 — Regression: Partitioning, Cross-Validation, and Benchmarking

We now compare the predictive performance of our model candidates using data partitioning and cross-validation. Mean Squared Error (MSE) is used to evaluate performance, with larger prediction errors receiving greater penalties.

Adjust the training share, random seed, and number of cross-validation folds to observe how model performance changes across different partitions. Toggle the fitted curves and adjust the number of spline knots to explore model flexibility. The gradient descent controls also allow you to change the learning rate, starting coefficients, and number of iterations to observe how the model minimizes C(β).

Compare expected in-sample error with expected out-of-sample error to identify potential underfitting and overfitting.

Part 4 — Regression: Tuning and Regularization

After comparing the initial models, we can investigate whether adjusting their complexity improves predictive performance. Ridge and lasso regularization introduce a penalty into C(β) to discourage excessively large coefficients, while splines and regression trees are tuned through their structural complexity.

Select a model, switch between ridge and lasso, and adjust the regularization parameter λ to observe changes in coefficients and prediction errors. For splines and trees, examine how the number of knots and tree depth affect performance. Compare the original and tuned models to determine whether tuning actually reduced expected out-of-sample error.

Part 5 — Classification: The Data and Its Descriptive Features

Unlike the regression problem, our classification problem predicts a binary outcome: whether a sunset will produce an afterglow (1) or not (0). Before estimating our models, we explore how atmospheric conditions differ between these two groups.

Use the dropdown menus to examine variable distributions, correlations, and differences between the two classes. Adjust the histogram settings and select different inputs for the scatter plot to identify conditions that may help distinguish afterglow from non-afterglow days. Consider how much overlap exists between the two classes.

Part 6 — Classification: Model Candidates

In this section, we introduce four classification models: the linear probability model, logit, probit, and classification tree. Although each model attempts to predict the same binary outcome, they differ in how they estimate probabilities and separate observations into classes.

Consider the advantages and limitations of each model structure, particularly how they handle nonlinear relationships and interactions between atmospheric variables. A more flexible classification model may capture additional patterns, but it may also be more susceptible to overfitting.

Part 7 — Classification: Partitioning, Cross-Validation, and Benchmarking

We now evaluate how accurately each classification model predicts afterglow. Accuracy measures the proportion of correctly classified observations, while AUC measures the model's ability to distinguish between the two classes across classification thresholds.

Adjust the training share, random seed, and number of cross-validation folds to investigate the consistency of model performance. Select different models and move the classification threshold slider to observe changes in the confusion matrix, sensitivity, specificity, and predicted classification regions. Use the input dropdown menus to visualize how each model separates the two classes.

Compare expected in-sample error with expected out-of-sample error, rather than selecting a model solely based on its training accuracy.

Part 8 — Classification: Tuning and Regularization

In this section, we investigate whether regularization and model tuning improve our ability to predict afterglow on unseen observations. Ridge and lasso regularization constrain the coefficients of the linear probability, logit, and probit models, while the classification tree is tuned by adjusting its depth.

Select a model and penalty type, then move the λ slider to observe how coefficient estimates and misclassification rates change. Use the button to jump to the λ selected through cross-validation. Compare the tuned and untuned models to determine whether reducing model complexity improved expected out-of-sample error. Keep in mind that regularization does not guarantee better predictive performance.

Part 9 — Closing: Comparing the Two Prediction Problems

Although regression and classification predict different types of outcomes, both follow the same fundamental model selection process: understanding the data, partitioning observations, comparing model structures, and tuning model complexity.

Reflect on how changing the controls throughout this activity affected expected in-sample error and expected out-of-sample error. Consider which models provided the best balance between bias and variance, whether tuning improved their performance, and which model you would recommend for each prediction problem. Ultimately, the preferred model should be supported by its ability to generalize rather than simply its ability to fit existing observations.
~~~~

## 4. Follow-up requests

1. Replication scripts: "Write one R script and one Python script that load my cleaned data and the exported training row indices, then reproduce every coefficient and every error in both benchmark tables and both regularization tables. ... Have each script print a table comparing its value, the page's value, and the difference, and flag any difference beyond three significant digits."
2. Place the Part texts: "Place my text at the top of the matching Parts and my closing in Part 9. Point out any number I quote that does not match what the page computes, and any statement that is conceptually wrong. Do not rewrite my text."
3. Re-fit the Part 2 and Part 3 material to the correct Parts (the Step 2 and Step 3 text was attached again with the page layout).
4. Audit: "Audit the page against the six acceptance tests and the rubric. For each item, say pass or fail and quote the evidence. ... Do not fix anything yet. Report only."
5. Diagrams and scroll boxes: "Do you think we can make this part into a diagram versus text? ... Also for some of the very long lists of variable can we show the first 5 and then turn it into a box where you can scroll in it to see the rest."
6. "You can go ahead and fix the stale references and text where needed. / Go ahead and add both python and R scripts to part 9 and add a copy button. / Draft a codebook based on the cleaning steps we went through. The source URLs are the ones I sent you. / Fix the tuning table from lambda. / Part 1 there is an empty panel ... We can remove this panel and just leave the texts."
7. Part 9 recommendations: your "What the two tasks had in common / Where they differed / Recommendation: regression / Recommendation: classification / Caveat to close on" text, followed by: "Go ahead and edit the text where it needs the minor corrections. Re-run the audit again afterwards."
8. "Can you now just make it look a bit more aesthetic? The overall white and black theme is a little harsh. Dont change any of the content though and make sure it is still easily readable."
9. This package: "Can you provide me these files in order, creating a brief readme file overview as well."
