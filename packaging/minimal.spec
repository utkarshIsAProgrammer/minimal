Name:           minimal
Version:        0.1.0
Release:        1%{?dist}
Summary:        Minimal - The Fluent, Modeless Code Editor
License:        MIT
URL:            https://github.com/utkarshIsAProgrammer/minimal
BuildArch:      x86_64

%description
Minimal is a VS Code-like editor built on Neovim. Ships a bundled
Neovim binary so no separate installation is required.

%install
mkdir -p %{buildroot}/opt/minimal %{buildroot}/usr/bin
cp -r * %{buildroot}/opt/minimal/
ln -s /opt/minimal/minimal %{buildroot}/usr/bin/minimal

%files
/opt/minimal
/usr/bin/minimal

%changelog
* Mon Dec 07 2026 Utkarsh Yadav <utkarshprogrammer2005@gmail.com> - 0.1.0-1
- Initial release
EOF
echo done