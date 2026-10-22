# Demos

## Nie ma SSH. Jest awaria.

The [short Polish Slidev talk and automatic incident demo](talos/incident-presentation/README.md) diagnose and restore kubelet on the disposable Talos worker.

```bash
cd talos
make incident-install incident-slides
```

## Talos CLI workshop

The [Slidev presentation and recreatable demos](talos/README.md) live under `talos/`.
Each demo has its own folder, preparation script, walkthrough, and YAML examples.

```bash
cd talos
make tools check slides-install build
make slides
```

Released demos use Talos v1.14.2. Native guest VM examples are development-only;
see the [verification report](talos/verification.md) for tested and untested paths.

## Original demo preparation notes

You are an engineer preparing demo for stakeholders. To ensure everything works as expected, you will use DemoMagic helper and few additional scripts. You need to create `./demo.sh` and `./pre-demo.sh` files to automate the demo preparation and execution process. Below are the steps you should follow to create these scripts:

1. **Create `./pre-demo.sh`**: This script will be responsible for setting up the environment. It will run the image cache generation script. It can be run and tested independently to ensure that the environment is correctly set up before the actual demo.

2. **Create `./demo.sh`**: This script will execute the demo. It will source the DemoMagic helper, show the pre-created patches, and run (or pretend to run if the command was used in `pre-demo.sh`) the list of commands specified in `./commands.sh`. It should also include any necessary setup or teardown steps to ensure a smooth demo experience. Remember to include comments in your scripts for clarity. The talosctl should be executed from the talos repository.

3. **Create** any additional files that are required by demo and not present, e.g. `apps/nginx.yaml`, ensure version match with cached images, etc.

The demo should be fully automatic - no typing, no manual enter. Use DemoMagic to it's full potential to create an engaging and interactive demo for the stakeholders. Make sure to test both scripts independently to ensure they work as expected before the actual demo.

Resources:
- Talos Repository: /home/shanduur/Repos/shanduur/talos
- Sidero Labs Docs: /home/shanduur/Repos/shanduur/siderolabs-docs/
- Precreated Patches: ./patches/*
- List of commands to execute: ./commands.sh 
- Demo template: ./demo-template.sh
- DemoMagic helper documentation: https://raw.githubusercontent.com/paxtonhare/demo-magic/refs/heads/master/README.md

Before implementing anything read the DemoMagic helper documentation to understand how it works and how to use it effectively in your scripts. This will help you create a more engaging and interactive demo for the stakeholders.
