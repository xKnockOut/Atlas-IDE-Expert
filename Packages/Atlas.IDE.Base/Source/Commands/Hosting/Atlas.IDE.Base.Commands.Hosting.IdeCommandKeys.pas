/// <summary>Setzt die zusätzlichen Tasten für Befehle der IDE (keys.ideCommands) auf deren Aktionen und nimmt sie
/// wieder zurück.</summary>
/// <remarks>
/// Zusätzliche Tasten für Befehle der IDE (#3759). Apply trägt jede gewünschte
/// Taste bei der Aktion gleichen Namens als weitere Taste ein
/// (SecondaryShortCuts); die eingebaute Taste (ShortCut) fasst Atlas nie an.
/// - Zurückgenommen wird nur, was Atlas selbst eingetragen hat: Eine Taste, die
///   die Aktion schon hatte, bleibt stehen, auch wenn sie in der Liste steht.
/// - Aktionen kommen und gehen mit den Packages der IDE. Atlas merkt sich nur
///   Name und Taste, nie die Aktion, und sucht sie bei jedem Apply neu; nach dem
///   Laden eines Packages trägt der nächste Aufruf die Taste wieder ein.
/// - Die Aktionsliste kommt vom Aufrufer (Shell: INTAServices.ActionList), damit
///   die Unit ohne Open Tools API auskommt und mit einer eigenen Liste
///   prüfbar ist.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.IdeCommandKeys;

interface

uses
  System.SysUtils,
  Vcl.ActnList,
  Atlas.Plugin.Commands.CustomKeys;

type
  /// <summary>Zusätzliche Tasten auf den Aktionen der IDE.</summary>
  TAtlasIdeCommandKeys = class
  private
    FActions: TFunc<TCustomActionList>;
    FApplied: TArray<TAtlasCommandKey>;
    /// <summary>Taste AKey bei ihrer Aktion in AList eintragen, wenn sie dort fehlt. True, wenn die Taste jetzt
    /// von Atlas stammt; AOurs: Atlas hat sie früher eingetragen.</summary>
    class function Hold(AList: TCustomActionList; const AKey: TAtlasCommandKey; AOurs: Boolean): Boolean; static;
    /// <summary>Die von Atlas eingetragene Taste AKey aus ihrer Aktion in AList entfernen.</summary>
    class procedure Release(AList: TCustomActionList; const AKey: TAtlasCommandKey); static;
  public
    /// <summary>AActions liefert die Aktionsliste der IDE, nil ohne.</summary>
    constructor Create(const AActions: TFunc<TCustomActionList>);
    /// <summary>Nimmt alle Tasten zurück.</summary>
    destructor Destroy; override;
    /// <summary>Aktion namens AName in AList; nil ohne. Gleichnamige: die erste.</summary>
    class function ActionNamed(AList: TCustomActionList; const AName: string): TCustomAction; static;
    /// <summary>Genau die Tasten AWanted eintragen und frühere, die nicht mehr dazugehören, zurücknehmen. Ohne
    /// Aktionsliste nichts.</summary>
    procedure Apply(const AWanted: TArray<TAtlasCommandKey>);
    /// <summary>Tasten, die gerade von Atlas stammen.</summary>
    property Applied: TArray<TAtlasCommandKey> read FApplied;
  end;

implementation

uses
  System.Classes,
  System.Actions,
  Vcl.Menus;

/// <summary>Platz der Taste AKey unter den weiteren Tasten von AAction; -1 ohne.</summary>
function SecondaryIndex(AAction: TCustomAction; AKey: Word): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to AAction.SecondaryShortCuts.Count - 1 do
  begin
    if AAction.SecondaryShortCuts.ShortCuts[mIndex] = TShortCut(AKey) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

{ TAtlasIdeCommandKeys }

constructor TAtlasIdeCommandKeys.Create(const AActions: TFunc<TCustomActionList>);
begin
  inherited Create;
  FActions := AActions;
end;

destructor TAtlasIdeCommandKeys.Destroy;
begin
  Apply(nil);
  inherited;
end;

class function TAtlasIdeCommandKeys.ActionNamed(AList: TCustomActionList; const AName: string): TCustomAction;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AList.ActionCount - 1 do
  begin
    if (AList.Actions[mIndex] is TCustomAction) and SameText(AList.Actions[mIndex].Name, AName) then
    begin
      Result := TCustomAction(AList.Actions[mIndex]);
      Break;
    end;
  end;
end;

class function TAtlasIdeCommandKeys.Hold(AList: TCustomActionList; const AKey: TAtlasCommandKey;
  AOurs: Boolean): Boolean;
var
  mAction: TCustomAction;
  mIndex: Integer;
begin
  mAction := ActionNamed(AList, AKey.CommandId);
  if mAction = nil then
  begin
    Exit(False);
  end;
  // Zuerst die weiteren Tasten: Was Atlas eingetragen hat, bleibt bekannt, auch wenn es später eingebaut wird.
  if SecondaryIndex(mAction, AKey.Key) >= 0 then
  begin
    Exit(AOurs);
  end;
  if mAction.ShortCut = TShortCut(AKey.Key) then
  begin
    Exit(False);
  end;
  mIndex := mAction.SecondaryShortCuts.Add(ShortCutToText(TShortCut(AKey.Key)));
  // Add liest die Taste aus dem Text zurück; Ziffernblock und Ziffernreihe heißen gleich, deshalb den Wert setzen.
  mAction.SecondaryShortCuts.Objects[mIndex] := TObject(NativeInt(AKey.Key));
  Result := True;
end;

class procedure TAtlasIdeCommandKeys.Release(AList: TCustomActionList; const AKey: TAtlasCommandKey);
var
  mAction: TCustomAction;
  mIndex: Integer;
begin
  mAction := ActionNamed(AList, AKey.CommandId);
  if mAction = nil then
  begin
    Exit;
  end;
  mIndex := SecondaryIndex(mAction, AKey.Key);
  if mIndex >= 0 then
  begin
    mAction.SecondaryShortCuts.Delete(mIndex);
  end;
end;

procedure TAtlasIdeCommandKeys.Apply(const AWanted: TArray<TAtlasCommandKey>);
var
  mList: TCustomActionList;
  mBefore: TArray<TAtlasCommandKey>;
  mKey: TAtlasCommandKey;
begin
  mList := nil;
  if Assigned(FActions) then
  begin
    mList := FActions();
  end;
  if mList = nil then
  begin
    Exit;
  end;
  mBefore := FApplied;
  FApplied := nil;
  for mKey in mBefore do
  begin
    if TAtlasCommandKeys.KeyOf(AWanted, mKey.CommandId) <> mKey.Key then
    begin
      Release(mList, mKey);
    end;
  end;
  for mKey in AWanted do
  begin
    if Hold(mList, mKey, TAtlasCommandKeys.KeyOf(mBefore, mKey.CommandId) = mKey.Key) then
    begin
      FApplied := TAtlasCommandKeys.WithKey(FApplied, mKey.CommandId, mKey.Key);
    end;
  end;
end;

end.
