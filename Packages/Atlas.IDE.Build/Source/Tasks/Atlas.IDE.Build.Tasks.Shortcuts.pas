/// <summary>Tasten und Statuszeilen der Projektaufgaben.</summary>
/// <remarks>
/// Tasten und Statuszeilen der Projektaufgaben (#900): je Aufgabe mit key eine
/// Tastenbindung (belegt die Shell über TAtlasTaskBindKey, Konflikte meldet die IDE-Seite) und je Aufgabe eine
/// Statuszeile mit dem letzten Lauf; ein Klick darauf startet sie. Der Läufer
/// (Atlas.IDE.Build.Tasks.Runner) legt beide nach jedem Neuladen neu an und meldet
/// den Text der Zeilen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Tasks.Shortcuts;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Build.Tasks.Contract;

type
  TAtlasTaskShortcuts = class
  private
    FBindKey: TAtlasTaskBindKey;
    FKeys: TObjectList<TObject>;
    FStatus: TArray<TAtlasStatusLine>;
    FStatusRefs: TArray<IAtlasStatusItem>;
  public
    /// <summary>ABindKey belegt eine Taste (nil: keine Tasten).</summary>
    constructor Create(const ABindKey: TAtlasTaskBindKey);
    destructor Destroy; override;
    /// <summary>Tasten und Statuszeilen entfernen.</summary>
    procedure Clear;
    /// <summary>Tasten und Statuszeilen für ATasks neu anlegen. ARun startet eine Aufgabe nach Namen und meldet
    /// selbst, warum nicht; AAlive sagt, ob der Läufer noch lebt (Klick auf eine Statuszeile).</summary>
    procedure Rebuild(const ATasks: TAtlasTaskDefinitions; const ARun: TProc<string>; const AAlive: TFunc<Boolean>);
    /// <summary>Statuszeile der Aufgabe AName: Text, Zustand und Kurzfassung ABrief.</summary>
    procedure Update(const AName, AText: string; AState: TAtlasStatusState; const ABrief: string);
    /// <summary>Kennung der Statuszeile der Aufgabe AName.</summary>
    class function StatusId(const AName: string): string; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Build.Tasks.Texts;

const
  cStatusOrder = 40;

function KeyAction(const ARun: TProc<string>; const AName: string): TProc;
begin
  Result :=
    procedure
    begin
      ARun(AName);
    end;
end;

function StatusAction(const ARun: TProc<string>; const AAlive: TFunc<Boolean>; const AName: string): TProc;
begin
  Result :=
    procedure
    begin
      if not AAlive() then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.Tasks,
        procedure
        begin
          ARun(AName);
        end);
    end;
end;

{ TAtlasTaskShortcuts }

constructor TAtlasTaskShortcuts.Create(const ABindKey: TAtlasTaskBindKey);
begin
  inherited Create;
  FBindKey := ABindKey;
  FKeys := TObjectList<TObject>.Create(True);
end;

destructor TAtlasTaskShortcuts.Destroy;
begin
  Clear;
  FreeAndNil(FKeys);
  FBindKey := nil;
  inherited Destroy;
end;

procedure TAtlasTaskShortcuts.Clear;
var
  mLine: TAtlasStatusLine;
begin
  if FKeys <> nil then
  begin
    FKeys.Clear;
  end;
  for mLine in FStatus do
  begin
    mLine.Detach;
    TAtlasStatusRegistry.Default.Remove(mLine.Id);
  end;
  FStatus := nil;
  FStatusRefs := nil;
end;

procedure TAtlasTaskShortcuts.Rebuild(const ATasks: TAtlasTaskDefinitions; const ARun: TProc<string>;
  const AAlive: TFunc<Boolean>);
var
  mIndex: Integer;
  mTask: TAtlasTaskDefinition;
  mBinding: TObject;
  mLine: TAtlasStatusLine;
begin
  Clear;
  for mIndex := 0 to High(ATasks) do
  begin
    mTask := ATasks[mIndex];
    if (mTask.Key <> 0) and Assigned(FBindKey) then
    begin
      mBinding := FBindKey('Atlas.Task' + IntToStr(mIndex), TAtlasTasksTexts.Fmt(TAtlasTasksTextId.KeyWhat,
        [mTask.Name]), mTask.Key, KeyAction(ARun, mTask.Name));
      if mBinding <> nil then
      begin
        FKeys.Add(mBinding);
      end;
    end;
    mLine := TAtlasStatusLine.Create(TAtlasStatusRegistry.Default, StatusId(mTask.Name), cStatusOrder + mIndex,
      StatusAction(ARun, AAlive, mTask.Name));
    FStatus := FStatus + [mLine];
    FStatusRefs := FStatusRefs + [mLine as IAtlasStatusItem];
    TAtlasStatusRegistry.Default.Add(mLine);
  end;
end;

procedure TAtlasTaskShortcuts.Update(const AName, AText: string; AState: TAtlasStatusState; const ABrief: string);
var
  mLine: TAtlasStatusLine;
begin
  for mLine in FStatus do
  begin
    if SameText(mLine.Id, StatusId(AName)) then
    begin
      mLine.Update(AText, AState, '', AName, ABrief);
    end;
  end;
end;

class function TAtlasTaskShortcuts.StatusId(const AName: string): string;
begin
  Result := 'atlas.task.' + AnsiLowerCase(AName);
end;

end.
