/// <summary>Testhilfe: DUnitX-Testprogramm ohne Prozess.</summary>
/// <remarks>
/// Run schreibt den NUnit-Bericht in die Datei aus --xmlfile und endet mit 0; mit dem Bericht cHangs endet es erst
/// durch Cancel (Zeitlimit, Abbruch). Merkt sich den letzten Aufruf.</remarks>
unit Atlas.Tests.FakeTestProgram;

interface

uses
  System.SyncObjs,
  Atlas.Common.Compiler.Contract;

type
  /// <summary>Testprogramm, das nur seinen Bericht schreibt.</summary>
  TFakeTestProgram = class(TInterfacedObject, ICompilerProcess)
  public const
    /// <summary>Bericht, bei dem das Programm nicht von selbst endet.</summary>
    cHangs = 'hangs';
  private
    /// <summary>Bericht; '' = keiner.</summary>
    FXml: string;
    /// <summary>Gesetzt durch Cancel.</summary>
    FCancelled: TEvent;
    /// <summary>Letzter Aufruf.</summary>
    FRequest: TCompilerRequest;
  public
    /// <summary>Programm mit dem Bericht AXml ('' = keiner).</summary>
    constructor Create(const AXml: string);
    /// <summary>Gibt das Ereignis frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    /// <inheritdoc/>
    procedure Cancel;
    /// <summary>NUnit-Bericht der Fixture U.TFix mit den Tests aus APassed (grün) und AFailed (rot, Meldung
    /// „Expected 3 but got 4“); ASkipped: übergangene.</summary>
    class function Report(const APassed, AFailed, ASkipped: TArray<string>): string; static;
    /// <summary>Letzter Aufruf.</summary>
    property Request: TCompilerRequest read FRequest;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  /// <summary>Option mit dem Namen der Berichtsdatei.</summary>
  cXmlOption = '--xmlfile:';

constructor TFakeTestProgram.Create(const AXml: string);
begin
  inherited Create;
  FXml := AXml;
  FCancelled := TEvent.Create(nil, True, False, '');
end;

destructor TFakeTestProgram.Destroy;
begin
  FCancelled.Free;
  inherited Destroy;
end;

function TFakeTestProgram.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
const
  /// <summary>So lange wartet ein hängendes Programm höchstens auf Cancel.</summary>
  cGiveUpMs = 20000;
var
  mArgument: string;
begin
  FRequest := ARequest;
  AOnLine('DUnitX');
  if FXml = cHangs then
  begin
    FCancelled.WaitFor(cGiveUpMs);
    raise ECompilerCancelled.Create('beendet');
  end;
  for mArgument in ARequest.Arguments do
  begin
    if mArgument.StartsWith(cXmlOption) and (FXml <> '') then
    begin
      TFile.WriteAllText(mArgument.Substring(Length(cXmlOption)), FXml, TEncoding.UTF8);
    end;
  end;
  Result := 0;
end;

procedure TFakeTestProgram.Cancel;
begin
  FCancelled.SetEvent;
end;

/// <summary>Testfälle ANames der Fixture U.TFix mit den Attributen AAttributes und dem Inhalt ABody.</summary>
function CasesOf(const ANames: TArray<string>; const AAttributes, ABody: string): string;
var
  mName: string;
begin
  Result := '';
  for mName in ANames do
  begin
    Result := Result + '<test-case name="U.TFix.' + mName + '" ' + AAttributes + ' time="0.010">' + ABody +
      '</test-case>';
  end;
end;

class function TFakeTestProgram.Report(const APassed, AFailed, ASkipped: TArray<string>): string;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?><test-results name="T.exe" total="1">' +
    '<test-suite type="Assembly" name="T.exe" executed="true"><results>' +
    '<test-suite type="TestFixture" name="TFix" executed="true"><results>' +
    CasesOf(APassed, 'executed="True" result="Success" success="True"', '') +
    CasesOf(AFailed, 'executed="True" result="Failure" success="False"',
    '<failure><message><![CDATA[Expected 3 but got 4]]></message></failure>') +
    CasesOf(ASkipped, 'executed="False" result="Ignored"', '') +
    '</results></test-suite></results></test-suite></test-results>';
end;

end.
