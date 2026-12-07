-- The input file is public in R2 (bi/publish_input.py).
SELECT * FROM read_csv('https://data.stefanzhelev.com/lab-input/energy/owid_energy.csv')
