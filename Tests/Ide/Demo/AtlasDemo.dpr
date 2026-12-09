program AtlasDemo;

{$APPTYPE CONSOLE}

uses
  Demo.Main in 'Source\Demo.Main.pas',
  Demo.Findings in 'Source\Demo.Findings.pas',
  Demo.Clean in 'Source\Demo.Clean.pas';

{$R *.res}

begin
  RunDemo;
end.
