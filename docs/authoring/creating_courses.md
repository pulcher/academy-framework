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
- **Total time and stage count:** how much learner time the whole course
  should take and the planned number of stages. Propose a stage count
  based on the outcomes and confirm it before creating stage files.
- **Audience and constraints:** who the course is for, format limits,
  and any required tools or context.
- **Mode:** whether this is a new course or an update. For an update,
  identify the existing course materials and anything that must be
  preserved.

If either anchor is unclear, resolve it before laying out stages. Avoid
filling gaps with unstated assumptions; list assumptions in the brief.
Ask about missing time or stage-count details instead of silently
choosing them.

## 2. Map the gap

Translate the end-result goal into measurable learning outcomes. Compare
those outcomes with the starting expectation and identify what learners
need to learn or practice in between. For an existing course, inventory
its content against the outcomes and decide what to keep, revise, add,
or remove.

## 3. Lay out the course

Organize the path into the agreed number of ordered stages and allocate
the total course time across them. Before filling in each stage
placeholder, ask and confirm:

- the stage's estimated time;
- which activities it includes, in what order, and how long each takes;
- what learners must know, complete, or have available before starting
  the stage; and
- what deliverables and evidence are required to complete the stage.

If a detail is not yet known, leave it marked as unresolved and ask
before treating the stage as complete. Stage times should fit the total
course estimate. Each stage should have a clear goal, deliverables, and
completion criteria. Place lessons and projects under the stage they
support:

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
- `templates/stage/README.md` — stage goal, timing, entry requirements,
  activities, deliverables, and completion criteria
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
