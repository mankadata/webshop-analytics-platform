# Step 2 - Setup: warehouse and dbt project

*Phase: Foundation · Step 2 of 12*

## Goal

The goal of this step is a running PostgreSQL warehouse and an empty dbt project that can
connect to it, with the layer structure decided before the first model is written.

Everything is defined in files, so the environment can be rebuilt on any machine, and in CI
(continuous integration: an automatic build and test that runs on GitHub after every change),
with the same result. If a setting only exists on my laptop, nobody else can reproduce my
work. If it is in a file in git, anyone can, and every change to it is reviewed and versioned
like any other code.

## Files - What I built

| File | What it answers |
|---|---|
| `docker-compose.yml` | Which database runs, and how is it started? |
| `requirements.txt` | Which Python packages are needed, in which versions? |
| `dbt_project.yml` | What does dbt build, and how? |
| `profiles.yml` | Where does dbt build it? |
| `macros/generate_schema_name.sql` | Which schema (a named group of tables in the database) does each model (one SQL file that builds one table or view) go to? |

The most important split is between `dbt_project.yml` and `profiles.yml`. The project file
describes what to build, and it is the same for every developer and every environment. The
profile describes where to build it, which server and which user, and that changes between my
laptop, CI and production. Because the two are kept apart, the models never contain
connection details, and the same code can run against any warehouse.

## The warehouse

Docker runs software in an isolated container that is built from a published image. Docker
Compose describes containers in a YAML file (a simple text format for settings), so starting the warehouse is not a long command
that someone has to remember. It is a file that can be read, reviewed and versioned, and
`docker compose up` starts everything in it.

```yaml
services:
  postgres:
    image: postgres:16-alpine           # official PostgreSQL 16 image
    container_name: webshop-postgres    # fixed name, so commands can refer to it
    environment:
      POSTGRES_USER: webshop
      POSTGRES_PASSWORD: webshop        # local development only, never a real password
      POSTGRES_DB: warehouse
    ports:
      - "5432:5432"                     # host port : container port, so localhost:5432 works
    volumes:
      - pgdata:/var/lib/postgresql/data # keep the data when the container is recreated
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U webshop -d warehouse"]
      interval: 5s
      timeout: 5s
      retries: 10

volumes:
  pgdata:
```

Let me walk through it from top to bottom.

**Image.** The image has a fixed major version, so the database version is part of the setup
and does not change on its own. The Alpine variant is the same PostgreSQL in a smaller
package, so it downloads faster.

**Environment variables.** They create the user and the database on the first start, so
there is no manual setup step. The password is only a local default, and the file says so
in a comment.

**Port.** The port mapping makes the database inside the container reachable on
`localhost:5432`. dbt and any SQL client can connect to it as if it was installed directly on
the machine.

**Volume.** The data is stored in a named volume, outside the container. Containers are meant
to be thrown away and recreated, but the data should survive that.

**Health check.** It tells Docker when the database is really ready to accept connections.
A started container is not the same as a ready database, and the difference is a few
seconds. `docker compose up --wait` waits for the health check, so the next command, a load
or a `dbt build`, does not fail because it started too early

The port mapping makes the database inside the container reachable on `localhost:5432`, so
dbt and any SQL client can connect to it as if it was installed on the machine. The data is
stored in a named volume outside the container. Containers are meant to be thrown away and
recreated, but the data should survive that.

## dbt and its adapter

dbt Core is a Python package, and `requirements.txt` is the standard Python way to list the
packages a project needs. `pip install -r requirements.txt` installs all of them. CI runs the
same command, so it works with exactly the same tools as I do.

```text
dbt-core~=1.12.0       # dbt engine and command line tool
dbt-postgres~=1.11.0   # adapter: lets dbt talk to PostgreSQL
```

The same file also lists the packages of the ingestion scripts: Faker, the PostgreSQL
driver, and an HTTP client for the ECB API (an API is a web service that returns data to a
program). Step 3 explains them.

Why two dbt packages? Because dbt itself does not know any database. `dbt-core` is the
engine. It reads the project, compiles the Jinja (a template language that adds variables and
functions to SQL) and the SQL, works out the order of the models from `ref()` (the function a
model uses to read another model), and runs the tests. The adapter translates all of this
into the language of one data platform. It knows how to connect, how to create a schema and
how to build a view or a table on that platform. The dbt documentation calls adapters an
[essential component of dbt](https://docs.getdbt.com/docs/connect-adapters), because they are
the link between dbt and every data platform it supports.

PostgreSQL has a special place among the adapters. dbt Labs uses `dbt-postgres` as its
[reference adapter](https://docs.getdbt.com/guides/adapter-creation), and most other adapters
are built on the same functionality.

This is also why the warehouse can be replaced later. The models stay the same, and only the
adapter changes, for example to `dbt-redshift`. Since dbt 1.8, adapters are released
separately from dbt Core, so their version numbers are different (1.12 and 1.11). This
confused me at first, but it is on purpose.

**Pinned versions.** `pip install dbt-core` would install whatever is newest on that day, so
the same project could behave differently next month. The compatible-release pin `~=1.12.0`
accepts bug-fix releases such as 1.12.1 or 1.12.2, but not the next minor version, which may
change how things work. This way the build is reproducible, and an upgrade is my own
decision, not a surprise on a Monday morning.

## The dbt project

`dbt_project.yml` is the file that makes a folder a dbt project, and dbt looks for it before
every command. It names the project, points to the connection profile, says where each kind
of file lives, and holds the configuration that applies to many models at once.

```yaml
name: webshop_analytics             # must match the key under "models:" below
profile: webshop_analytics          # which profile in profiles.yml holds the connection

models:
  webshop_analytics:
    staging:
      +schema: staging
      +materialized: view
    intermediate:
      +schema: intermediate
      +materialized: view
    marts:
      +schema: marts
      +materialized: table
```

Later steps add documentation and governance settings to the same file, such as
`persist_docs` and `meta` with the owner of each area.

### Folders

he idea behind the layers is separation of concerns. Each layer has one job, and the data
flows in one direction only: from the sources through staging and intermediate to the marts.

- **Staging** only renames and casts, one model per source table.
- **Intermediate** joins the data and applies the business rules.
- **Marts** are shaped for the people who use them.

When every model has a clear place, a mistake is easy to find, and no business rule is hidden
inside a cleaning step. dbt Labs describes the staging layer as the common set of
[building blocks](https://docs.getdbt.com/best-practices/how-we-structure/2-staging) for
everything that comes later.

Folders work well for this, because configurations in dbt cascade. A setting on a folder
applies to every model inside it, and a more specific setting wins, as the
[dbt materialization guide](https://docs.getdbt.com/best-practices/materializations/5-best-practices)
explains.

So the layer of a model is simply the folder it lives in. No model has to repeat its schema
or its materialization (whether it is built as a view or a table). A new model gets the right
settings automatically, and a single model can still override them in its own `config()`
block. The folder is also a selector: `dbt build --select staging` builds one layer, and
`dbt build --select marts.finance` builds one business area.

The layer names follow the dbt convention: staging, intermediate, marts. The medallion names
(bronze, silver, gold) are noted in the file as well, for readers who come from the lakehouse
world.

### Materializations - Views in staging and intermediate, tables in marts

A view stores only the query. It is always up to date and costs nothing to build, but it runs
its query every time someone reads it. A table stores the result. It is fast to read, but it
has to be rebuilt to show new data. dbt Labs gives a simple rule for choosing between them:

> "Golden Rule of Materializations: Start with models as views, when they take too long to
> query, make them tables, when the tables take too long to build, make them incremental."
>
> ([dbt docs: Best practices for materializations](https://docs.getdbt.com/best-practices/materializations/5-best-practices))

The same guide explains why the layers are treated differently. Staging models are rarely
queried directly by end users. They also need to stay in sync with the source data, because
the later models are built on them. So they are views. Marts are the opposite: end users
query them directly, so they need to be fast, and they are tables.

The rule also tells me when to make an exception. Two heavy intermediate models, the cleaned
web events and the sessions in step 6, became tables in their own `config()` block. As views,
every model that uses them would run the same expensive query again and again.

## Connection

The profile tells dbt how to connect to the warehouse, and `dbt_project.yml` refers to it by
its name.

```yaml
webshop_analytics:                  # profile name, referenced in dbt_project.yml
  target: dev                       # default target when no --target is given
  outputs:
    dev:                            # local development target
      type: postgres                # which adapter to use (dbt-postgres)
      host: "{{ env_var('WAREHOUSE_HOST', 'localhost') }}"
      port: "{{ env_var('WAREHOUSE_PORT', '5432') | int }}"
      user: "{{ env_var('WAREHOUSE_USER', 'webshop') }}"
      password: "{{ env_var('WAREHOUSE_PASSWORD', 'webshop') }}"   # no secret in git
      dbname: "{{ env_var('WAREHOUSE_DB', 'warehouse') }}"
      schema: analytics             # default schema for models without a custom schema
      threads: 4                    # how many models dbt may build in parallel
```

**Targets.** A profile can hold several targets. Today there is only `dev`, but `ci` or
`prod` could be added later, each with its own server. `target: dev` is the default, and
`dbt build --target prod` would switch the whole project to production without changing a
single model. Here you can see the split between what and where at work. And `type: postgres`
chooses the adapter, which connects this file to `requirements.txt`.

**Environment variables.** Every connection value is read with `env_var('NAME', 'default')`.
When dbt runs, it looks for the environment variable, and it uses the second argument only if
the variable is not set. The defaults here are the harmless local values from
`docker-compose.yml`, so on a laptop the project works right after cloning. In CI or in
production, the real values are set as environment variables and replace the defaults.

**Small details.** A few things are there for technical reasons. The whole `{{ ... }}`
expression is in quotes, because otherwise YAML would try to read the curly brackets itself,
before dbt sees them. The port has `| int`, because environment variables are always text,
and the adapter expects a number. `threads: 4` lets dbt build up to four independent models
at the same time.

**Is it safe in git?** The usual advice is to keep `profiles.yml` out of git, because it
normally holds passwords. Here every value that could be secret comes from an environment
variable, which is exactly what
[`env_var()`](https://docs.getdbt.com/reference/dbt-jinja-functions/env_var) is for. The
[profiles.yml documentation](https://docs.getdbt.com/docs/core/connect-data-platform/profiles.yml)
recommends the same: environment variables keep credentials out of the file. So nothing
secret is committed, the structure of the connection is visible and reviewed like any other
code, and CI passes the real values as environment variables. Airflow will do the same in
step 12.


## Schemas

Without `+schema`, every model would land in the same schema. Separate schemas make the
layers visible in the database, and they make it possible to set access rules per layer. In
production, analysts would only get access to the marts, and not to the unfinished building
blocks.

There is one surprise here. By default, dbt does not use the custom schema name on its own.
It puts the target schema from the profile (`analytics`) in front of it, so the marts would be
built into `analytics_marts`. This is useful when several developers share one database,
because each of them gets their own schemas, and nobody overwrites anybody else's work.

A project can replace this rule with its own macro (a reusable piece of code). If the project
contains a macro called `generate_schema_name`, dbt
[uses it instead of the default](https://docs.getdbt.com/docs/build/custom-schemas).

```sql
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
```

A model without a custom schema goes to the target schema (`analytics`), and every other model
goes to the schema named for its folder: `staging`, `intermediate` or `marts`.

I have to be honest here: the dbt documentation warns against exactly this simple version.

> "If you're modifying how dbt generates schema names, don't just replace
> `{{ default_schema }}_{{ custom_schema_name | trim }}` with `{{ custom_schema_name | trim }}`
> in the generate_schema_name macro."
>
> ([dbt docs: Custom schemas](https://docs.getdbt.com/docs/build/custom-schemas))

The reason is that two developers building into the same database would both write into
`marts`, and they would overwrite each other's tables. This project has one developer and one
database, and CI builds into its own fresh container. So the clean names are safe here, and
easier to read. In a team I would keep the prefix in development, and use the clean names
only in production. The dbt guide on
[customizing schemas](https://docs.getdbt.com/guides/customize-schema-alias) shows this
pattern, where an environment variable decides which rule applies.

## Checks - How I verified it

```bash
docker compose up -d --wait        # container reports "Healthy"
docker compose exec postgres psql -U webshop -d warehouse -c "select version();"
dbt --version                      # Core 1.12.x, postgres 1.11.x
dbt debug                          # Connection test: OK ... All checks passed!
```

`dbt debug` checks the whole chain at once: the project file is valid, the profile is found,
the adapter is installed and the connection works. When it says "All checks passed!", the
foundation is ready, and the first data can arrive.

## Learn more

- [dbt docs: Connect to adapters](https://docs.getdbt.com/docs/connect-adapters)
- [dbt docs: About profiles.yml](https://docs.getdbt.com/docs/core/connect-data-platform/profiles.yml)
- [dbt docs: About env_var function](https://docs.getdbt.com/reference/dbt-jinja-functions/env_var)
- [dbt docs: How we structure our dbt projects, Staging](https://docs.getdbt.com/best-practices/how-we-structure/2-staging)
- [dbt docs: Materializations best practices](https://docs.getdbt.com/best-practices/materializations/1-guide-overview)
- [dbt docs: Custom schemas](https://docs.getdbt.com/docs/build/custom-schemas)
- [dbt Learn course: Materializations fundamentals](https://learn.getdbt.com/courses/materializations-fundamentals)

## Next

Data sources: the six source systems, their exports and the raw layer.
