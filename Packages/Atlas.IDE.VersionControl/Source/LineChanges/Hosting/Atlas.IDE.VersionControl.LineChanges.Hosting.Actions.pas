/// <summary>Befehle zu einem Block der Änderungsmarken: Zurücksetzen und Beiseitelegen.</summary>
/// <remarks>
/// Befehle zu einem Block der Änderungsmarken (#507, #898), für das Fenster „alter Stand“ und die Befehle am Cursor:
/// - Revert setzt den Block auf den Stand der Vergleichsbasis zurück, als ein Rückgängig-Schritt im Puffer (#397).
/// - Shelve hält ihn samt Umgebung fest und gibt ihn der Ablage „Beiseitegelegt“; sie setzt ihn über Revert zurück,
///   sobald er gespeichert ist. Ohne Ablage (editor.shelveHunks aus) gibt es den Befehl nicht.
/// Beides gilt nur, solange der Vergleich zum Text im Puffer passt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Actions;

interface

uses
  Atlas.IDE.VersionControl.LineChanges.Hosting.Data;

type
{$SCOPEDENUMS ON}
  /// <summary>Was sich mit einem Block tun lässt, in der Reihenfolge der Anzeige.</summary>
  TAtlasLineAction = (Revert, Shelve);
{$SCOPEDENUMS OFF}

  /// <summary>Angebotene Befehle, in der Reihenfolge der Anzeige.</summary>
  TAtlasLineActionList = TArray<TAtlasLineAction>;

  /// <summary>Führt die Befehle zu einem Block der beobachteten Datei aus.</summary>
  TAtlasLineActions = class
  private
    FServices: TAtlasLineChangesServices;
    FData: TAtlasIdeLineChangesData;
    /// <summary>Gilt der Vergleich noch und gibt es den Block AChange?</summary>
    function Valid(AChange: Integer): Boolean;
    /// <summary>Setzt den Block AChange zurück; meldet einen Fehler. False, wenn er im Puffer bleibt.</summary>
    function Revert(AChange: Integer): Boolean;
    /// <summary>Legt den Block AChange beiseite.</summary>
    procedure Shelve(AChange: Integer);
  public
    /// <summary>Befehle zum Stand AData über die Dienste AServices; AData gehört dem Aufrufer.</summary>
    constructor Create(AData: TAtlasIdeLineChangesData; const AServices: TAtlasLineChangesServices);
    /// <summary>Befehle, die es jetzt gibt.</summary>
    function Available: TAtlasLineActionList;
    /// <summary>Beschriftungen zu AActions.</summary>
    class function Captions(const AActions: TAtlasLineActionList): TArray<string>; static;
    /// <summary>Führt AAction für den Block AChange aus; ohne Block (-1) eine Zeile in der Meldungsansicht,
    /// wirkungslos, wenn der Vergleich nicht mehr gilt.</summary>
    procedure Run(AAction: TAtlasLineAction; AChange: Integer);
    /// <summary>Block an der Zeile ALine (0-basiert); -1 ohne oder wenn der Vergleich nicht mehr gilt.</summary>
    function ChangeAt(ALine: Integer): Integer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Editor.LineChanges.Edits,
  Atlas.Plugin.Editor.LineChanges.Shelf,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

const
  /// <summary>So viele Zeilen Umgebung je Seite hält ein beiseitegelegter Block fest, wie git.</summary>
  cContext = 3;
  cCaptions: array[TAtlasLineAction] of TAtlasVcsLineChangesTextId = (TAtlasVcsLineChangesTextId.ChangeRevert,
    TAtlasVcsLineChangesTextId.ChangeShelve);

{ TAtlasLineActions }

constructor TAtlasLineActions.Create(AData: TAtlasIdeLineChangesData; const AServices: TAtlasLineChangesServices);
begin
  inherited Create;
  FData := AData;
  FServices := AServices;
end;

function TAtlasLineActions.Valid(AChange: Integer): Boolean;
begin
  Result := FData.Fresh and (AChange >= 0) and (AChange <= High(FData.Changes));
end;

function TAtlasLineActions.Available: TAtlasLineActionList;
begin
  Result := TAtlasLineActionList.Create(TAtlasLineAction.Revert);
  if Assigned(FServices.Shelf.Ready) and FServices.Shelf.Ready() then
  begin
    Result := Result + TAtlasLineActionList.Create(TAtlasLineAction.Shelve);
  end;
end;

class function TAtlasLineActions.Captions(const AActions: TAtlasLineActionList): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AActions));
  for mIndex := 0 to High(AActions) do
  begin
    Result[mIndex] := TAtlasVcsLineChangesTexts.Text(cCaptions[AActions[mIndex]]);
  end;
end;

procedure TAtlasLineActions.Run(AAction: TAtlasLineAction; AChange: Integer);
begin
  if AChange < 0 then
  begin
    FServices.Message(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.NoChangeHere));
  end;
  // Nur zum Stand, den der Benutzer gesehen hat.
  if not Valid(AChange) then
  begin
    Exit;
  end;
  case AAction of
    TAtlasLineAction.Revert:
      Revert(AChange);
    TAtlasLineAction.Shelve:
      Shelve(AChange);
  end;
end;

function TAtlasLineActions.Revert(AChange: Integer): Boolean;
var
  mEdit: TAtlasLineEdit;
  mError: string;
begin
  mEdit := TAtlasLineChanges.Revert(FData.Changes[AChange], FData.Lines, FData.LineBreak);
  // Ein Rückgängig-Schritt im Puffer (#397); Strg+Z stellt die Änderung wieder her.
  mError := FServices.CodeEdits.Apply(TAtlasLineEdits.InFile(FData.FileName, mEdit), TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.ChangeRevertAction)).Error;
  Result := mError = '';
  if not Result then
  begin
    FServices.Message(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
  end;
end;

procedure TAtlasLineActions.Shelve(AChange: Integer);
begin
  FServices.Shelf.Take(FData.FileName, FData.Head.Base,
    TAtlasHunkShelf.Capture(FData.Changes[AChange], FData.Lines, cContext),
    function: Boolean
    begin
      Result := Revert(AChange);
    end);
end;

function TAtlasLineActions.ChangeAt(ALine: Integer): Integer;
begin
  Result := -1;
  if FData.Fresh then
  begin
    Result := TAtlasLineChanges.ChangeAt(FData.Changes, ALine, Length(FData.Lines));
  end;
end;

end.
