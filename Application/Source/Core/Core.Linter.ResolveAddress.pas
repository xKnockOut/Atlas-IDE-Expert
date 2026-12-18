/// <summary>--resolve-address: ordnet die Absturzadresse einer Delphi-Meldung mit der Map-Datei einer Quelltextzeile
/// zu.</summary>
/// <remarks>
/// Host-Rolle Core: --resolve-address "&lt;Meldung oder Adresse&gt;" --map &lt;Datei&gt; [--base &lt;Ladeadresse&gt;]
/// (#3856). Ordnet
/// die Absturzadresse einer Delphi-Meldung („Exception ERangeError in Modul X.bpl bei 0089CDC2“) über die Map-Datei
/// Segment, Offset, Routine und Zeile zu und nennt bei ERangeError/EIntOverflow die Laufzeitprüfung
/// (Atlas.Common.Diagnostics.CrashAddress). Ausgabe auf stdout bzw. in --output; Exit-Code 0, 3 bei Aufruffehlern.
/// Nur lesend.</remarks>
unit Core.Linter.ResolveAddress;

interface

uses
  Core.CommandLine;

type
  TLinterResolveAddress = class
  public
    /// <summary>Exit-Code 0; 3 ohne Map, mit unlesbarer Map, ungültiger Basis oder ohne Adresse.</summary>
    class function Run(const AOptions: TCommandLineOptions): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Diagnostics.CrashAddress,
  Atlas.Text.CrashReport,
  Atlas.Text.MapFile,
  Core.Linter.Output;

{$SCOPEDENUMS ON}

type
  TLinterResolveAddressText = (MapMissing, MapUnreadable, BadBase, NoAddress);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterResolveAddressText] of TAtlasText = (
    (De: '--resolve-address braucht --map <Datei> (Linker-Option „Map-Datei: Detailliert“)';
     En: '--resolve-address needs --map <file> (linker option "Map file: Detailed")'),
    (De: 'Die Map-Datei %s lässt sich nicht lesen: %s'; En: 'The map file %s cannot be read: %s'),
    (De: '--base ist keine Hexzahl: %s'; En: '--base is not a hex number: %s'),
    (De: 'In „%s“ steht keine Adresse (Meldung wie „Exception ERangeError in Modul X.bpl bei 0089CDC2“ oder ' +
      'Hexzahl)';
     En: '"%s" contains no address (message like "Exception ERangeError in module X.bpl at 0089CDC2" or hex ' +
      'number)'));

{ TLinterResolveAddress }

class function TLinterResolveAddress.Run(const AOptions: TCommandLineOptions): Integer;
var
  mQuery: TCrashAddressQuery;
  mBase: UInt64;
  mMap: TMapFile;
begin
  TLinterOutput.Warnings(AOptions);
  Result := TFindingsOutput.cExitFailure;
  mBase := 0;
  if AOptions.SbomMap = '' then
  begin
    TLinterOutput.Error(cTexts[TLinterResolveAddressText.MapMissing].Text);
    Exit;
  end;
  if (Trim(AOptions.ResolveBase) <> '') and not TCrashReports.TryParseHex(Trim(AOptions.ResolveBase), mBase) then
  begin
    TLinterOutput.Error(cTexts[TLinterResolveAddressText.BadBase].Fmt([AOptions.ResolveBase]));
    Exit;
  end;
  if not TCrashAddresses.TryParse(AOptions.ResolveAddress, mQuery) then
  begin
    TLinterOutput.Error(cTexts[TLinterResolveAddressText.NoAddress].Fmt([Trim(AOptions.ResolveAddress)]));
    Exit;
  end;
  try
    mMap := TMapFile.CreateFromFile(AOptions.SbomMap);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(cTexts[TLinterResolveAddressText.MapUnreadable].Fmt([AOptions.SbomMap, E.Message]));
      Exit;
    end;
  end;
  try
    TLinterOutput.Write(AOptions, TCrashAddresses.Describe(mMap, mQuery, mBase) + sLineBreak);
    Result := TFindingsOutput.cExitClean;
  finally
    mMap.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.ResolveAddress', cTexts);

end.
