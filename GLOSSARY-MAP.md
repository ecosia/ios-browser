# Glossary Map

## Contexts

- [Firefox Upgrade](./firefox-ios/EcosiaUpgrade/GLOSSARY.md): the process and vocabulary for reconciling Ecosia's customizations with a new upstream Firefox iOS release.
- [Agentic Delivery](./firefox-ios/EcosiaAgents/GLOSSARY.md): the process and vocabulary for handing iOS tickets to a chain of AI agents that carry them to a pull request on `main`, with a human as the final gate.

## Relationships

- **Agentic Delivery → Firefox Upgrade**: agent pull requests target `main` only, never an Upgrade branch; their merged work reaches the Upgrade branch through a Main sync like any other production change.
