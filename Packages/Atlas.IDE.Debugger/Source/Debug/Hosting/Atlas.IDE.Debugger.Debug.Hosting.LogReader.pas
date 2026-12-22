/// <summary>Thread, der Logdateien während einer Debug-Sitzung mitliest und die neuen Zeilen bereithält.</summary>
/// <remarks>
/// Lesender Thread zum Mitlesen von Logdateien (#4002): fragt alle cPollMs jede Datei nach neuen Zeilen
/// (IAtlasLogTail) und legt sie in eine gesperrte Liste, die der Hauptthread mit TakeLines leert. So hält ein langsames
/// Netzlaufwerk die IDE nicht an. Finish liest nach dem Ende des Programms noch, was da ist, und beendet den Thread.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogReader;

interface

uses
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.LogTail;

type
  /// <summary>Thread, der mehrere Logdateien abfragt und neue Zeilen sammelt.</summary>
  TAtlasIdeLogReader = class(TThread)
  public const
    /// <summary>Abstand, in dem die Dateien gelesen werden.</summary>
    cPollMs = 500;
    /// <summary>So viele Zeilen warten höchstens auf den Hauptthread; die ältesten fallen weg.</summary>
    cMaxWaiting = 20000;
  private
    /// <summary>Eine Leseposition je Datei; nur im Thread benutzt.</summary>
    FTails: TArray<IAtlasLogTail>;
    /// <summary>Schützt FLines.</summary>
    FLock: TCriticalSection;
    /// <summary>Gelesene Zeilen, noch nicht abgeholt.</summary>
    FLines: TList<string>;
    /// <summary>Weckt den Thread vor dem nächsten Abfragen.</summary>
    FWake: TEvent;
    /// <summary>Noch einmal bis zum Ende lesen, dann aufhören.</summary>
    FFinishing: Boolean;
    /// <summary>Legt ALines für den Hauptthread bereit; leere Zeilen zählen nicht.</summary>
    procedure Append(const ALines: TArray<string>);
    /// <summary>Liest jede Datei einmal; True, wenn eine sofort weitere Zeilen hat.</summary>
    function PollAll: Boolean;
    /// <summary>Liest bis zum Finish bzw. Terminate.</summary>
    procedure Read;
  protected
    /// <summary>Fragt die Dateien ab, bis Finish oder Terminate kommt.</summary>
    procedure Execute; override;
    /// <summary>Weckt den Thread, damit er sofort endet.</summary>
    procedure TerminatedSet; override;
  public
    /// <summary>Liest ATails ab ihrem jetzigen Ende mit.</summary>
    constructor Create(const ATails: TArray<IAtlasLogTail>);
    /// <summary>Bricht das Lesen ab und wartet auf den Thread.</summary>
    destructor Destroy; override;
    /// <summary>Das Programm ist beendet: den Rest lesen, dann endet der Thread (Finished).</summary>
    procedure Finish;
    /// <summary>Neue Zeilen seit dem letzten Aufruf.</summary>
    function TakeLines: TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeLogReader }

constructor TAtlasIdeLogReader.Create(const ATails: TArray<IAtlasLogTail>);
begin
  FTails := ATails;
  FLock := TCriticalSection.Create;
  FLines := TList<string>.Create;
  FWake := TEvent.Create(nil, False, False, '');
  inherited Create(False);
end;

destructor TAtlasIdeLogReader.Destroy;
begin
  Terminate;
  // Wartet auf das Ende des Threads; erst danach sind Liste und Sperre frei.
  inherited Destroy;
  FreeAndNil(FWake);
  FreeAndNil(FLines);
  FreeAndNil(FLock);
end;

procedure TAtlasIdeLogReader.TerminatedSet;
begin
  inherited;
  if FWake <> nil then
  begin
    FWake.SetEvent;
  end;
end;

procedure TAtlasIdeLogReader.Finish;
begin
  FFinishing := True;
  FWake.SetEvent;
end;

procedure TAtlasIdeLogReader.Append(const ALines: TArray<string>);
var
  mLine: string;
begin
  FLock.Enter;
  try
    for mLine in ALines do
    begin
      if Trim(mLine) <> '' then
      begin
        FLines.Add(mLine);
      end;
    end;
    if FLines.Count > cMaxWaiting then
    begin
      FLines.DeleteRange(0, FLines.Count - cMaxWaiting);
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasIdeLogReader.TakeLines: TArray<string>;
begin
  FLock.Enter;
  try
    Result := FLines.ToArray;
    FLines.Clear;
  finally
    FLock.Leave;
  end;
end;

function TAtlasIdeLogReader.PollAll: Boolean;
var
  mTail: IAtlasLogTail;
  mLines: TArray<string>;
begin
  Result := False;
  for mTail in FTails do
  begin
    if not Terminated then
    begin
      Result := mTail.Poll(mLines) or Result;
      Append(mLines);
    end;
  end;
end;

procedure TAtlasIdeLogReader.Read;
var
  mTail: IAtlasLogTail;
  mLast, mMore: Boolean;
begin
  for mTail in FTails do
  begin
    mTail.Start;
  end;
  mLast := False;
  while not Terminated and not mLast do
  begin
    // Vor dem Lesen gemerkt: Was bis zum Ende des Programms geschrieben wurde, kommt so noch mit.
    mLast := FFinishing;
    // Bis jede Datei zu Ende gelesen ist.
    repeat
      mMore := PollAll;
    until Terminated or not mMore;
    if not mLast then
    begin
      FWake.WaitFor(cPollMs);
    end;
  end;
  for mTail in FTails do
  begin
    Append(mTail.Flush);
  end;
end;

procedure TAtlasIdeLogReader.Execute;
begin
  // Ein Fehler beim Lesen wird protokolliert; das Fenster zeigt dann nur bis dahin.
  try
    Read;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

end.
