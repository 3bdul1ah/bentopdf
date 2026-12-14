BentoPDF Desktop 2.8.12 for Ubuntu and Debian

This installer targets 64-bit Intel and AMD PCs. It was prepared on Ubuntu 24.04.

Install

Open the .deb in your software installer or run the following command in the
download folder.

    sudo apt install ./bentopdf-desktop_2.8.12-1_amd64.deb

Open BentoPDF from the applications menu. To add a desktop icon, use the
Create Desktop Shortcut action in your applications menu. You can also run
the following command.

    bentopdf --create-desktop-shortcut

BentoPDF opens in its own window and processes PDFs offline. English OCR is
included. It runs without a local web server and includes its own Electron
runtime and sandbox helper.

Remove

    sudo apt remove bentopdf-desktop

If you created a desktop shortcut, you can delete BentoPDF.desktop from your
desktop afterward.

Sharing and rebuilding

Share the .deb and the accompanying source archive together. SHA256SUMS lists
both file hashes. Run sha256sum -c SHA256SUMS in the download folder to check
them.

The source archive includes BentoPDF's source, the desktop wrapper, packaging
scripts, and information about bundled components. To rebuild on x86-64 Linux,
install Node.js 22, npm 12, curl, unzip, desktop-file-utils and dpkg-deb. Extract
the archive, then run desktop/build.sh from the extracted top-level folder.
The build downloads Electron and the dependencies pinned by BentoPDF's lockfile.
