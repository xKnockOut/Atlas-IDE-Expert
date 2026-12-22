unit Atlas.Tests.IdePluginFake;

// Testhilfe: laufende IDE mit Atlas-Plugin für den MCP-Server. Sie legt die Dateien des Plugins unter
// TAppData.Local\Atlas an, gilt nur für diesen Prozess-Host als laufend und beantwortet Aufträge im Warteschritt,
// ohne Thread und ohne Wartezeit. Eine echte IDE auf demselben Rechner bleibt unberührt.

interface

uses
  System.SysUtils,
  Mcp.Contract.Process;

type
  /// <summary>Prozess-Host, der genau eine IDE kennt und deren Plugin spielt. Als IMcpProcessHost halten.</summary>
  TIdePluginFake = class(TInterfacedObject, IMcpProcessHost)
  private
    FPid: Cardinal;
    FAnswer: string;
    FRequests: TArray<string>;
    /// <summary>Datei des Plugins mit dem Präfix APrefix zu dieser IDE.</summary>
    function StateFile(const APrefix: string): string;
    /// <summary>Übernimmt den ersten Auftrag in AFolder und beantwortet ihn mit Answer.</summary>
    procedure TakeRequest(const AFolder: string);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ordner der Plugin-Dateien (%LOCALAPPDATA%\Atlas).</summary>
    class function Folder: string; static;
    /// <summary>editor-dirty-Datei der IDE; AMembers sind die Felder außer pid als JSON ohne Klammern.</summary>
    procedure Publish(const AMembers: string);
    /// <summary>ide-context-Datei der IDE mit dem Inhalt AText.</summary>
    procedure PublishContext(const AText: string);
    /// <summary>Letzter Auftrag als JSON-Text; '' ohne.</summary>
    function LastRequest: string;
    /// <inheritdoc/>
    function Running(APid: Cardinal): Boolean;
    /// <inheritdoc/>
    function CurrentProcessId: Cardinal;
    /// <inheritdoc/>
    function FolderWait(const AFolder: string; APollMs, ASafetyMs: Cardinal): TProc;
    /// <summary>Prozessnummer der IDE.</summary>
    property Pid: Cardinal read FPid;
    /// <summary>Antwort auf den nächsten Auftrag als JSON-Text.</summary>
    property Answer: string read FAnswer write FAnswer;
  end;

implementation

uses
  System.IOUtils,
  Adapters.Mcp.Process,
  Atlas.Text.AppData,
  Atlas.Text.IdeContext;

const
  cDirtyPrefix = 'editor-dirty-';
  /// <summary>Über jeder echten Prozessnummer; dazu die eigene, damit parallele Testläufe sich nicht stören.
  /// </summary>
  cPidBase = 1000000000;
  cInboxes: array[0..3] of string = ('ide-edits', 'ide-builds', 'ide-debug', 'ide-questions');

{ TIdePluginFake }

constructor TIdePluginFake.Create;
begin
  inherited Create;
  FPid := cPidBase + TMcpProcessAdapter.New.CurrentProcessId;
  ForceDirectories(Folder);
end;

destructor TIdePluginFake.Destroy;
var
  mInbox: string;
begin
  System.SysUtils.DeleteFile(StateFile(cDirtyPrefix));
  System.SysUtils.DeleteFile(StateFile(TIdeContexts.cPrefix));
  for mInbox in cInboxes do
  begin
    if TDirectory.Exists(TPath.Combine(TPath.Combine(Folder, mInbox), UIntToStr(FPid))) then
    begin
      TDirectory.Delete(TPath.Combine(TPath.Combine(Folder, mInbox), UIntToStr(FPid)), True);
    end;
  end;
  inherited;
end;

class function TIdePluginFake.Folder: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;

function TIdePluginFake.StateFile(const APrefix: string): string;
begin
  Result := TPath.Combine(Folder, APrefix + UIntToStr(FPid) + '.json');
end;

procedure TIdePluginFake.Publish(const AMembers: string);
begin
  TFile.WriteAllText(StateFile(cDirtyPrefix), Format('{"pid":%s,%s}', [UIntToStr(FPid), AMembers]), TEncoding.UTF8);
end;

procedure TIdePluginFake.PublishContext(const AText: string);
begin
  TFile.WriteAllText(StateFile(TIdeContexts.cPrefix), AText, TEncoding.UTF8);
end;

procedure TIdePluginFake.TakeRequest(const AFolder: string);
var
  mFile: string;
begin
  for mFile in TDirectory.GetFiles(AFolder, '*.json') do
  begin
    if not mFile.EndsWith('.result.json') then
    begin
      FRequests := FRequests + [TFile.ReadAllText(mFile, TEncoding.UTF8)];
      TFile.WriteAllText(ChangeFileExt(mFile, '.result.json'), FAnswer, TEncoding.UTF8);
      TFile.Delete(mFile);
      Exit;
    end;
  end;
end;

function TIdePluginFake.LastRequest: string;
begin
  Result := '';
  if FRequests <> nil then
  begin
    Result := FRequests[High(FRequests)];
  end;
end;

function TIdePluginFake.Running(APid: Cardinal): Boolean;
begin
  Result := APid = FPid;
end;

function TIdePluginFake.CurrentProcessId: Cardinal;
begin
  Result := FPid;
end;

function TIdePluginFake.FolderWait(const AFolder: string; APollMs, ASafetyMs: Cardinal): TProc;
begin
  Result :=
    procedure
    begin
      TakeRequest(AFolder);
    end;
end;

end.
