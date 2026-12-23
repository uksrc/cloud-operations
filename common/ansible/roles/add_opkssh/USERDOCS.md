## How to access a VM with OPKSSH

1. Install OPKSSH on to your local machine here: <https://github.com/openpubkey/opkssh> - follow the steps below depending on your systemOS (this guide is for MacOS users but can be addapted for Linux/Windows systems). The easiest way to do this on a MAC is with brew:

        brew tap openpubkey/opkssh
        brew install opkssh

    Or alternatively if you don't have brew installed: please note if you choose the alternative you need to run a `sudo mv opkssh /usr/local/bin/` afterwards to manually move your OPKSSH into your /usr/local/bin/.

        curl -L https://github.com/openpubkey/opkssh/releases/latest/download/opkssh-osx-amd64 -o opkssh; chmod +x opkssh

2. Create folder to store your OPKSSH credentials

        mkdir -p ~/.opk

3. Run `nano ~/.opk/config.yml` & copy in the below:

        ---
        default_provider: skaiam
        providers:
            - alias: skaiam
              issuer: https://ska-iam.stfc.ac.uk/
              client_id: 2c4c4d8e-d577-42ad-a798-743201578a61
              scopes: openid email profile
              access_type: offline
              prompt: consent
              redirect_uris:
                - http://localhost:3000/login-callback
                - http://localhost:10001/login-callback
                - http://localhost:11110/login-callback

4. Modify your .ssh/config file using `nano ~/.ssh/config` and insert the below - Please note to change "your-username" to your SKAIAM username:

        Host [your-deployment]
        User your-username
        Hostname [floating-ip-or-hostname]
        IdentityAgent "~/.ssh/id_ecdsa"
        ForwardAgent yes

5. Run:

        opkssh login skaiam

   This will create a new window in your browser to verify your login using SKAIAM - Please select prompt me again next time to avoid issues.

6. Finally, to access the virtual machine, run:

        ssh [your-deployment]
