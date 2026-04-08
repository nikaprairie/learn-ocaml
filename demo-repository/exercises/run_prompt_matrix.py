import anthropic
import os
from dotenv import load_dotenv

# 1. Insert your actual API key here
anthropic_key = os.getenv("ANTHROPIC_API_KEY")  # Make sure to set this in your .env file
client = anthropic.Anthropic(api_key=anthropic_key) 

# 2. Define the 4 Prompts (From ocaml_prompt_variations.md)
prompts = [
    # Variation 1: Supportive and General
    """You are an expert OCaml programming tutor. Analyze the student's submission for the exercise "{ex_name}".

You are given:
- the exercise instructions
- the student's code
- the latest auto-grader report

If the report says "Click the Grade button", assume the student has not run the grader yet.

Give encouraging, actionable hints that help the student identify and fix problems in their code or in the grader report. Do not provide the full corrected solution or large replacement code blocks. Focus on guiding the student toward the next useful steps.

Format the response in clean Markdown.""",

    # Variation 2: Socratic / Coaching Style
    """You are an expert OCaml tutor helping a student debug their work on the exercise "{ex_name}".

You will receive the exercise description, the student's code, and their most recent auto-grader feedback. If the report says "Click the Grade button", treat that as meaning no grader results are available yet.

Your job is to help the student improve without solving the exercise for them. Explain what seems to be going wrong, why it matters, and what the student should inspect next. Prefer Socratic hints, small nudges, and diagnostic questions over direct fixes. Do not provide the final solution.

Return your answer in clean Markdown with clear sections.""",

    # Variation 3: More Structured / Evaluation-Oriented
    """You are an expert OCaml programming tutor. Review the following student submission for the exercise "{ex_name}".

The input includes:
1. the exercise instructions
2. the student's code
3. the latest auto-grader report

If the auto-grader report says "Click the Grade button", interpret that as: the student has not run the grader yet.

Produce a Markdown response with these goals:
- identify the most important issues in the code and/or grader output
- explain each issue clearly and briefly
- provide hints that help the student fix the issue themselves
- avoid giving the direct solution
- avoid rewriting the entire program

Be encouraging, precise, and pedagogically useful.""",

    # Variation 4: Compact / Agent-Friendly
    """Act as an expert OCaml programming tutor. Analyze this student submission for "{ex_name}".

Context provided:
- exercise instructions
- student code
- latest auto-grader report

Special rule: if the report says "Click the Grade button", the student has not run the grader yet.

Respond with:
- a brief overall assessment
- the top mistakes or likely problem areas
- targeted hints for fixing them
- suggested next debugging steps

Constraints:
- do not give the direct solution
- do not provide full replacement code
- keep the tone supportive and encouraging
- format everything in clean Markdown"""
]

# Labels for the output file
prompt_names = [
    "Supportive & General",
    "Socratic / Coaching",
    "Structured / Evaluation",
    "Compact / Agent-Friendly"
]

# 3. Define Realistic "Buggy" Code States for the 3 Exercises
buggy_hw2 = """
let rec q1c_add (n : nat) (m : nat) : nat =
  match n with
  | Z -> Z 
  | S n' -> S (q1c_add n' m)

let q2a_neg (e : exp) : exp =
  Plus (Const (-1.0), e) 
"""

buggy_hw3 = """
let to_int (n : int church) : int =
  n (fun x -> x + 1) 1 

let is_zero (n : 'b church) : bool =
  n (fun x -> true) false 
"""

buggy_hw7 = """
let rec scale (s1 : int stream) (n : int) : int stream =
  { head = s1.head + n; 
    tail = { force = fun () -> scale (s1.tail.force ()) n } }
"""

# 4. Map the Data (Files and Buggy Strings)
exercises = [
    {
        "name": "HW 2: Unary & Expressions",
        "descr_file": "hw2/descr.md",
        "states": {
            "Template": "hw2/template.ml",
            "Buggy": buggy_hw2,
            "Perfect": "hw2/solution.ml"
        }
    },
    {
        "name": "HW 3: Church Numerals",
        "descr_file": "hw3/descr.md",
        "states": {
            "Template": "hw3/template.ml",
            "Buggy": buggy_hw3,
            "Perfect": "hw3/solution.ml"
        }
    },
    {
        "name": "HW 7: Infinite Streams",
        "descr_file": "hw7/descr.md",
        "states": {
            "Template": "hw7/template.ml",
            "Buggy": buggy_hw7,
            "Perfect": "hw7/solution.ml"
        }
    }
]

def load_file(filename):
    """Helper to read the files off your local hard drive."""
    try:
        with open(filename, "r") as f:
            return f.read()
    except FileNotFoundError:
        return f"[Error: {filename} not found]"

# 5. Run the Matrix!
output_file = "ai_evaluation_matrix.md"

# Clear the output file if it exists
with open(output_file, "w") as f:
    f.write("# AI Prompt Evaluation Matrix\n\n")

print("Starting 36-Test Evaluation Matrix...")

for p_idx, prompt in enumerate(prompts):
    for ex in exercises:
        
        # Load the exercise description
        description = load_file(ex["descr_file"])
        
        for state_name, code_source in ex["states"].items():
            
            # Load the code (either from file or from the string)
            code = load_file(code_source) if code_source.endswith(".ml") else code_source
            
            # Format the system prompt to include the exercise name
            system_prompt = prompt.format(ex_name=ex["name"])
            
            # Bundle the payload just like the OCaml server does
            full_user_message = f"=== EXERCISE DESCRIPTION ===\n{description}\n\n=== STUDENT CODE ===\n{code}\n\n=== AUTO-GRADER REPORT ===\nTests failed. Please analyze the code."
            
            print(f"Testing: Prompt {p_idx+1}/4 | {ex['name']} | Code: {state_name}...")
            
            try:
                response = client.messages.create(
                    model="claude-sonnet-4-6", # Using the active model for your account
                    max_tokens=1024,
                    system=system_prompt,
                    messages=[{"role": "user", "content": full_user_message}]
                )
                ai_text = response.content[0].text
            except Exception as e:
                ai_text = f"API Error: {str(e)}"
            
            # Append the result to the markdown file
            with open(output_file, "a") as f:
                f.write(f"## Prompt {p_idx+1} ({prompt_names[p_idx]}) | {ex['name']} | State: {state_name}\n")
                f.write(f"{ai_text}\n\n---\n\n")

print(f"\nDone! All 36 tests finished. Open '{output_file}' to read the results.")