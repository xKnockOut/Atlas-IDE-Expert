/// <summary>An- und Abmelden der geladenen Module als Methodenreferenzen, damit Base es in der laufenden IDE
/// wiederholen kann.</summary>
/// <remarks>
/// Jedes Modul meldet sich in seiner Initialisierung über Load an und in der Finalisierung über Unload ab (gerufen
/// über TAtlasModuleHost). Dazwischen steht es hier mit beiden Methoden: Der Selbsttest „Entladen“ (#3926) ruft sie
/// über IAtlasModuleCycle in der laufenden IDE. Die Referenzen gehören zum Code des Moduls und verschwinden darum vor
/// dem Entladen seines Packages.
/// Die Liste besteht ab der Unit-Initialisierung; nach der Finalisierung von Base tun die Aufrufe nichts. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.Modules.Entries;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Ein geladenes Modul und seine beiden Methoden.</summary>
  TAtlasModuleEntry = record
    Id: string;
    /// <summary>Meldet das Modul an; False, wenn Base es nicht zulässt.</summary>
    Enter: TFunc<Boolean>;
    /// <summary>Meldet das Modul ab; ohne Anmeldung geschieht nichts.</summary>
    Leave: TProc;
  end;

  /// <summary>Die geladenen Module in der Reihenfolge ihres Ladens.</summary>
  TAtlasModuleEntries = class
  private class var
    FItems: TList<TAtlasModuleEntry>;
    /// <summary>Stelle des Moduls AId; -1 ohne.</summary>
    class function IndexOf(const AId: string): Integer; static;
    /// <summary>Nimmt AEntry auf; ein Eintrag derselben Kennung wird ersetzt.</summary>
    class procedure Add(const AEntry: TAtlasModuleEntry); static;
    /// <summary>Vergisst das Modul AId samt seinen Methoden.</summary>
    class procedure Remove(const AId: string); static;
  public
    /// <summary>Legt die Liste an.</summary>
    class constructor Create;
    /// <summary>Gibt die Liste frei; danach tun die Aufrufe nichts.</summary>
    class destructor Destroy;
    /// <summary>Meldet das Modul AId mit AEnter an und nimmt es auf, wenn Base es zulässt.</summary>
    class procedure Load(const AId: string; const AEnter: TFunc<Boolean>; const ALeave: TProc); static;
    /// <summary>Vergisst das Modul AId, meldet es mit ALeave ab und beendet eine Beobachtung seines Packages AModule
    /// (HInstance).</summary>
    class procedure Unload(const AId: string; AModule: NativeUInt; const ALeave: TProc); static;
    /// <summary>Sucht das Modul AId.</summary>
    class function Find(const AId: string; out AEntry: TAtlasModuleEntry): Boolean; static;
    /// <summary>Kennungen in der Reihenfolge des Ladens.</summary>
    class function Ids: TArray<string>; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.LateCalls;

{ TAtlasModuleEntries }

class constructor TAtlasModuleEntries.Create;
begin
  FItems := TList<TAtlasModuleEntry>.Create;
end;

class destructor TAtlasModuleEntries.Destroy;
begin
  FreeAndNil(FItems);
end;

class function TAtlasModuleEntries.IndexOf(const AId: string): Integer;
begin
  Result := -1;
  if FItems <> nil then
  begin
    Result := FItems.Count - 1;
    while (Result >= 0) and (FItems[Result].Id <> AId) do
    begin
      Dec(Result);
    end;
  end;
end;

class procedure TAtlasModuleEntries.Add(const AEntry: TAtlasModuleEntry);
var
  mIndex: Integer;
begin
  if FItems = nil then
  begin
    Exit;
  end;
  mIndex := IndexOf(AEntry.Id);
  if mIndex >= 0 then
  begin
    FItems[mIndex] := AEntry;
  end
  else
  begin
    FItems.Add(AEntry);
  end;
end;

class procedure TAtlasModuleEntries.Remove(const AId: string);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  if mIndex >= 0 then
  begin
    FItems.Delete(mIndex);
  end;
end;

class procedure TAtlasModuleEntries.Load(const AId: string; const AEnter: TFunc<Boolean>; const ALeave: TProc);
var
  mEntry: TAtlasModuleEntry;
begin
  if AEnter() then
  begin
    mEntry.Id := AId;
    mEntry.Enter := AEnter;
    mEntry.Leave := ALeave;
    Add(mEntry);
  end;
end;

class procedure TAtlasModuleEntries.Unload(const AId: string; AModule: NativeUInt; const ALeave: TProc);
begin
  Remove(AId);
  ALeave();
  TAtlasLateCalls.Unwatch(AModule);
end;

class function TAtlasModuleEntries.Find(const AId: string; out AEntry: TAtlasModuleEntry): Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TAtlasModuleEntry);
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if Result then
  begin
    AEntry := FItems[mIndex];
  end;
end;

class function TAtlasModuleEntries.Ids: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  if FItems = nil then
  begin
    Exit;
  end;
  SetLength(Result, FItems.Count);
  for mIndex := 0 to FItems.Count - 1 do
  begin
    Result[mIndex] := FItems[mIndex].Id;
  end;
end;

end.
