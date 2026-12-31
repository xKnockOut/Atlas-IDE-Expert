/// <summary>Zählt Aufrufe, die ein Modul nach dem Abmelden noch erreichen.</summary>
/// <remarks>
/// Modulregel 3 verlangt: Nach dem Abmelden erreicht nichts mehr das Modul. Der Selbsttest „Entladen“ (#3926) meldet
/// ein Modul ab, lässt die IDE weiterlaufen und beobachtet so lange dessen Package (Watch). Die Stellen, über die
/// Atlas Code eines Moduls ruft, melden jeden Eintrag: TAtlasMainThread und die Antworten an Module über Note,
/// TAtlasGuard.Run über NoteEvent (Zeitgeber oder Ereignis). Gehört der Code zu einem beobachteten Package, zählt der
/// Aufruf mit Weg und Methode; Unwatch beendet das und liefert die Zahlen. Ohne Beobachtung kostet ein Eintrag einen
/// Vergleich. Alles darf aus jedem Thread kommen.</remarks>
unit Atlas.Plugin.Diagnostics.LateCalls;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Contract.LateCalls;

type
  TAtlasLateCalls = class
  private type
    /// <summary>Späte Aufrufe einer Methode mit dem Package, zu dem sie gehört.</summary>
    TNote = record
      Module: NativeUInt;
      Call: TAtlasLateCall;
    end;
  private class var
    FLock: TObject;
    FWatched: TList<NativeUInt>;
    FNotes: TList<TNote>;
    FWatching: Boolean;
    FInTimer: TFunc<Boolean>;
    /// <summary>Unter FLock: ein Aufruf ARoutine auf dem Weg AKind im Package AModule mehr.</summary>
    class procedure Count(AModule: NativeUInt; AKind: TAtlasLateCallKind; const ARoutine: string); static;
    /// <summary>Unter FLock: die Zahlen zu AModule; ATake: danach vergessen.</summary>
    class function Collect(AModule: NativeUInt; ATake: Boolean): TArray<TAtlasLateCall>; static;
  public
    /// <summary>Sperre und Listen anlegen.</summary>
    class constructor Create;
    /// <summary>Beobachtung beenden, Listen und Sperre freigeben.</summary>
    class destructor Destroy;
    /// <summary>Ab jetzt zählt jeder Aufruf in das Package AModule (HInstance); frühere Zahlen dazu entfallen.
    /// 0 wird übergangen.</summary>
    class procedure Watch(AModule: NativeUInt); static;
    /// <summary>Beobachtung von AModule beenden; Ergebnis die späten Aufrufe seit Watch.</summary>
    class function Unwatch(AModule: NativeUInt): TArray<TAtlasLateCall>; static;
    /// <summary>Späte Aufrufe von AModule bisher, in der Reihenfolge ihres ersten Auftretens.</summary>
    class function Calls(AModule: NativeUInt): TArray<TAtlasLateCall>; static;
    /// <summary>Atlas ruft gleich den Code hinter der Methodenreferenz AReference auf dem Weg AKind.</summary>
    class procedure Note(AKind: TAtlasLateCallKind; const AReference); static;
    /// <summary>Wie Note für einen Aufruf der IDE: Zeitgeber, wenn InTimer das sagt, sonst Ereignis.</summary>
    class procedure NoteEvent(const AReference); static;
    /// <summary>Wird gerade ein Package beobachtet?</summary>
    class property Watching: Boolean read FWatching;
    /// <summary>Verarbeitet der Hauptthread gerade die Nachricht eines Zeitgebers? Setzt der Selbsttest für die Dauer
    /// eines Laufs; ohne zählen Zeitgeber als Ereignisse.</summary>
    class property InTimer: TFunc<Boolean> read FInTimer write FInTimer;
  end;

implementation

uses
  Atlas.Text.Locked,
  Atlas.Plugin.Diagnostics.Internals.CodeOwner;

const
  /// <summary>Anfangsgrößen der Listen: beobachtete Packages und verschiedene Methoden.</summary>
  cWatchedCapacity = 4;
  cNoteCapacity = 16;

{ TAtlasLateCalls }

class constructor TAtlasLateCalls.Create;
begin
  FLock := TAtlasSharedLock.New;
  FWatched := TList<NativeUInt>.Create;
  FWatched.Capacity := cWatchedCapacity;
  FNotes := TList<TNote>.Create;
  FNotes.Capacity := cNoteCapacity;
end;

class destructor TAtlasLateCalls.Destroy;
begin
  FWatching := False;
  FInTimer := nil;
  FreeAndNil(FNotes);
  FreeAndNil(FWatched);
  FreeAndNil(FLock);
end;

class function TAtlasLateCalls.Collect(AModule: NativeUInt; ATake: Boolean): TArray<TAtlasLateCall>;
var
  mCalls: TList<TAtlasLateCall>;
  mIndex: Integer;
begin
  mCalls := TList<TAtlasLateCall>.Create;
  try
    for mIndex := 0 to FNotes.Count - 1 do
    begin
      if FNotes[mIndex].Module = AModule then
      begin
        mCalls.Add(FNotes[mIndex].Call);
      end;
    end;
    Result := mCalls.ToArray;
  finally
    mCalls.Free;
  end;
  if not ATake then
  begin
    Exit;
  end;
  for mIndex := FNotes.Count - 1 downto 0 do
  begin
    if FNotes[mIndex].Module = AModule then
    begin
      FNotes.Delete(mIndex);
    end;
  end;
end;

class procedure TAtlasLateCalls.Count(AModule: NativeUInt; AKind: TAtlasLateCallKind; const ARoutine: string);
var
  mIndex: Integer;
  mNote: TNote;
begin
  for mIndex := 0 to FNotes.Count - 1 do
  begin
    mNote := FNotes[mIndex];
    if (mNote.Module = AModule) and (mNote.Call.Kind = AKind) and (mNote.Call.Routine = ARoutine) then
    begin
      Inc(mNote.Call.Count);
      FNotes[mIndex] := mNote;
      Exit;
    end;
  end;
  mNote.Module := AModule;
  mNote.Call.Kind := AKind;
  mNote.Call.Routine := ARoutine;
  mNote.Call.Count := 1;
  FNotes.Add(mNote);
end;

class procedure TAtlasLateCalls.Watch(AModule: NativeUInt);
begin
  if (AModule = 0) or (FLock = nil) then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    Collect(AModule, True);
    if FWatched.IndexOf(AModule) < 0 then
    begin
      FWatched.Add(AModule);
    end;
    FWatching := True;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TAtlasLateCalls.Unwatch(AModule: NativeUInt): TArray<TAtlasLateCall>;
begin
  Result := nil;
  if FLock = nil then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    Result := Collect(AModule, True);
    FWatched.Remove(AModule);
    FWatching := FWatched.Count > 0;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TAtlasLateCalls.Calls(AModule: NativeUInt): TArray<TAtlasLateCall>;
begin
  Result := nil;
  if FLock = nil then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    Result := Collect(AModule, False);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TAtlasLateCalls.Note(AKind: TAtlasLateCallKind; const AReference);
var
  mModule: NativeUInt;
begin
  if not FWatching then
  begin
    Exit;
  end;
  mModule := TAtlasCodeOwner.ModuleOf(AReference);
  TMonitor.Enter(FLock);
  try
    if FWatched.IndexOf(mModule) >= 0 then
    begin
      Count(mModule, AKind, TAtlasCodeOwner.EntryName(AReference));
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TAtlasLateCalls.NoteEvent(const AReference);
var
  mKind: TAtlasLateCallKind;
begin
  if not FWatching then
  begin
    Exit;
  end;
  mKind := TAtlasLateCallKind.Notifier;
  if Assigned(FInTimer) and FInTimer() then
  begin
    mKind := TAtlasLateCallKind.Timer;
  end;
  Note(mKind, AReference);
end;

end.
