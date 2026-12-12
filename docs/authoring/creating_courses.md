# Creating or Updating Courses

Start with a course brief, then design the learning path before writing
individual lessons. The brief is the source of truth for both generating
a new course and adapting an existing one.

## 1. Complete the course brief

Copy [the course template](../../templates/course/README.md) into the
course directory and fill in:

- **Starting expectation:** what learners are expected to know or do
  when they begin, including prerequisites and available tools.
- **End-result goal:** what learners will be able to demonstrate or
  produce when they finish. Make this observable and specific.
- **Audience and constraints:** who the course is for, time or format
  limits, and any required tools or context.
- **Mode:** whether this is a new course or an update. For an update,
  identify the existing course materials and anything that must be
  preserved.

If either anchor is unclear, resolve it before laying out stages. Avoid
filling gaps with unstated assumptions; list assumptions in the brief.

## 2. Map the gap

Translate the end-result goal into measurable learning outcomes. Compare
those outcomes with the starting expectation and identify what learners
need to learn or practice in between. For an existing course, inventory
its content against the outcomes and decide what to keep, revise, add,
or remove.

## 3. Lay out the course

Organize the path into ordered stages. Each stage should have a clear
goal, deliverables, and completion criteria. Place lessons and projects
under the stage they support:

```text
<course>/
  README.md
  stages/
    01-<stage>/
      README.md
      lessons/
      projects/
```

Use the files in `templates/` as the starting point:

- `templates/course/README.md` — course brief and course-level plan
- `templates/stage/README.md` — stage goal, deliverables, completion
  criteria
- `templates/lesson/README.md` — lesson objectives, concepts, exercises,
  next steps
- `templates/project/README.md` — project goal, requirements,
  deliverables, verification

Number stages and learning activities in their intended order. Ensure
each stage contributes to one or more outcomes, and the final stage
provides evidence for the end-result goal.

## 4. Check alignment

Before considering the course ready, verify that:

- the starting expectation is explicit and does not require unlisted
  prerequisites;
- outcomes describe demonstrable skills or knowledge;
- every outcome is taught and practiced by at least one lesson or
  project;
- stage completion criteria and project verification describe evidence,
  not just activity completion;
- the final assessment demonstrates the stated end result; and
- an update preserves only material that still supports the goals and
  fits the course layout.

Keep the brief and course overview current when the design changes.
