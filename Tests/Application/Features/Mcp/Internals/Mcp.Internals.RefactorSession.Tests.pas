unit Mcp.Internals.RefactorSession.Tests;

// Ein Aufruf von refactor (#2150): Der Host sieht die geöffnete Datei mit ihrem Text und bekommt sie auch nach einem
// Fehler wieder geschlossen; unlesbare Dateien und Merge-Konflikte erreichen ihn nicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpRefactorSessionTests = class
  public
    /// <summary>Öffnen, Aktionen abfragen, schließen.</summary>
    [Test]
    procedure OpensAsksAndCloses;
    /// <summary>Scheitert der Host, ist die Datei danach trotzdem geschlossen.</summary>
    [Test]
    procedure ClosesAfterFailure;
    /// <summary>Eine unlesbare Datei ist ein Fehler des Werkzeugs, ohne Zugriff auf den Host.</summary>
    [Test]
    procedure RefusesUnreadableFile;
    /// <summary>Mit kind lehnt ein Merge-Konflikt den Umbau ab.</summary>
    [Test]
    procedure RefusesConflict;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Mcp.Contract.Errors,
  Mcp.Contract.Refactor,
  Mcp.Internals.EditTools,
  Mcp.Internals.RefactorSession,
  Mcp.Internals.RefactorTools;

const
  cSource = 'unit Probe;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  cConflict = 'unit Probe;'#13#10'<<<<<<< HEAD'#13#10'interface'#13#10'======='#13#10'interface '#13#10 +
    '>>>>>>> andere'#13#10'implementation'#13#10'end.'#13#10;

type
  /// <summary>Host ohne Umbauten; schreibt die Aufrufe mit.</summary>
  TRecordingHost = class(TInterfacedObject, IMcpRefactorHost)
  private
    FCalls: TStrings;
    FFails: Boolean;
  public
    constructor Create(ACalls: TStrings; AFails: Boolean);
    procedure Open(const AFileName, AText: string);
    procedure Close(const AFileName: string);
    function Actions(const AFileName: string; const ARange: TTextRange): TJSONArray;
    function Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
  end;

{ TRecordingHost }

constructor TRecordingHost.Create(ACalls: TStrings; AFails: Boolean);
begin
  inherited Create;
  FCalls := ACalls;
  FFails := AFails;
end;

procedure TRecordingHost.Open(const AFileName, AText: string);
begin
  FCalls.Add('open ' + AFileName + ' ' + IntToStr(Length(AText)));
end;

procedure TRecordingHost.Close(const AFileName: string);
begin
  FCalls.Add('close ' + AFileName);
end;

function TRecordingHost.Actions(const AFileName: string; const ARange: TTextRange): TJSONArray;
begin
  FCalls.Add('actions ' + AFileName);
  if FFails then
  begin
    raise EMcpToolError.Create('Host');
  end;
  Result := TJSONArray.Create;
end;

function TRecordingHost.Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
begin
  FCalls.Add('execute ' + ACommand);
  Result := nil;
end;

/// <summary>Führt refactor mit AKind für Probe.pas mit dem Text ASource ('' = nicht lesbar) aus; die Aufrufe am Host,
/// dahinter „Fehler“ nach einem EMcpToolError.</summary>
function CallsOf(const ASource, AKind: string; AFails: Boolean = False): string;
var
  mCalls: TStringList;
  mHost: IMcpRefactorHost;
  mIndex: ISymbolIndex;
  mEdit: TMcpEditTools;
  mRequest: TMcpRefactorRequest;
begin
  mCalls := TStringList.Create;
  mIndex := TSymbolIndex.Create;
  mEdit := TMcpEditTools.Create(mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := ASource;
      Result := ASource <> '';
    end, nil, nil, nil);
  try
    mHost := TRecordingHost.Create(mCalls, AFails);
    mRequest := Default(TMcpRefactorRequest);
    mRequest.FileName := 'Probe.pas';
    mRequest.Kind := AKind;
    try
      TMcpRefactorSession.Run(mEdit, mHost, mRequest);
    except
      on EMcpToolError do
      begin
        mCalls.Add('Fehler');
      end;
    end;
    mCalls.LineBreak := ',';
    Result := mCalls.Text.TrimRight([',']);
  finally
    mEdit.Free;
    mCalls.Free;
  end;
end;

{ TMcpRefactorSessionTests }

procedure TMcpRefactorSessionTests.OpensAsksAndCloses;
begin
  Assert.AreEqual(Format('open Probe.pas %d,actions Probe.pas,close Probe.pas', [Length(cSource)]),
    CallsOf(cSource, ''));
end;

procedure TMcpRefactorSessionTests.ClosesAfterFailure;
begin
  Assert.AreEqual(Format('open Probe.pas %d,actions Probe.pas,close Probe.pas,Fehler', [Length(cSource)]),
    CallsOf(cSource, '', True));
end;

procedure TMcpRefactorSessionTests.RefusesUnreadableFile;
begin
  Assert.AreEqual('Fehler', CallsOf('', ''));
end;

procedure TMcpRefactorSessionTests.RefusesConflict;
begin
  Assert.AreEqual('Fehler', CallsOf(cConflict, 'invertCondition'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpRefactorSessionTests);

end.
