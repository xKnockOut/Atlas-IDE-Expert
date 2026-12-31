/// <summary>Stand des Dialogs „Startprofile bearbeiten“ ohne VCL und Open Tools API: Zeilen, Felder, Namen und
/// Mängel.</summary>
/// <remarks>
/// Startprofile bearbeiten (#2300), Stand des Dialogs ohne VCL und Open Tools API (IAtlasStartEditModel in
/// Atlas.IDE.Build.StartProfiles.Contract.Edit).
/// - Die Zeilen sind die Profile der Auswahl (Atlas.Plugin.StartProfiles.Store.Merge): erst die gemeinsamen aus der
///   .atlas, nur lesbar, dann die persönlichen. Ein persönliches Profil, das ein gemeinsames gleichen Namens verdeckt,
///   ist keine Zeile; Atlas.IDE.Build.StartProfiles.Internals.Flow.ReplacePersonal behält es.
/// - Ein Name gilt nur einmal (ohne Groß-/Kleinschreibung) über alle Zeilen, auch gegen die gemeinsamen, sonst
///   verdeckte eines das andere. Die Umgebung ist der Text „NAME=Wert;NAME=Wert“ der .dproj.
/// - Eine Aufgabe before/after, die es im Projekt nicht gibt, bleibt in der Zeile stehen und wird als fehlend
///   gemeldet (kein Mangel: das Profil lässt sich speichern, der Start fällt dann aus bzw. läuft ohne sie).
/// - Personal liefert die persönlichen Profile, wie sie in die lokale Datei kommen; ActiveAfter folgt dem
///   Umbenennen des aktiven Profils.</remarks>
unit Atlas.IDE.Build.StartProfiles.Internals.Edit.Model;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Build.StartProfiles.Contract.Edit;

type
  TAtlasStartEditModel = class(TInterfacedObject, IAtlasStartEditModel)
  private type
    TItem = record
      Name: string;
      Parameters: string;
      WorkingDir: string;
      Host: string;
      Environment: string;
      Before: string;
      After: string;
      /// <summary>Logdateien, eine je Zeile bzw. mit „;“ getrennt.</summary>
      LogFiles: string;
      Team: Boolean;
      /// <summary>Name beim Öffnen des Dialogs; '' bei einem neuen oder kopierten Profil.</summary>
      Original: string;
    end;
  private
    FItems: TArray<TItem>;
    FTasks: TArray<string>;
    FNewName: string;
    FCopyFormat: string;
    FChanged: Boolean;
    /// <summary>Fehlt die Aufgabe AName unter den Projektaufgaben (ein leerer Name fehlt nie)?</summary>
    function TaskMissing(const AName: string): Boolean;
    /// <summary>Trägt eine andere Zeile als AExcept den Namen AName (ohne Groß-/Kleinschreibung)?</summary>
    function TakenBy(const AName: string; AExcept: Integer): Boolean;
    /// <summary>Mangel der Zeile AIndex (leerer oder doppelter Name, ungültige Umgebung); gemeinsame Zeilen haben
    /// keinen. Fehlende Aufgaben sind kein Mangel; die nennt Row als BeforeMissing und AfterMissing.</summary>
    function ProblemOf(AIndex: Integer): TAtlasStartEditProblem;
    /// <summary>ABase oder, wenn der Name vergeben ist, ABase mit der nächsten freien Nummer.</summary>
    function UniqueName(const ABase: string): string;
    /// <summary>Hängt AItem als Zeile an, merkt die Änderung und gibt ihren Index zurück.</summary>
    function Append(const AItem: TItem): Integer;
    /// <summary>Zeile aus dem Profil AEntry der Auswahl.</summary>
    class function ItemOf(const AEntry: TAtlasStartProfileEntry): TItem; static;
  public
    /// <summary>AEntries sind die Profile der Auswahl; ATasks die Namen der Projektaufgaben; ANewName der Name eines
    /// neuen Profils, ACopyFormat der einer Kopie (%s = Name der Vorlage).</summary>
    constructor Create(const AEntries: TArray<TAtlasStartProfileEntry>; const ATasks: TArray<string>;
      const ANewName, ACopyFormat: string);
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function Row(AIndex: Integer): TAtlasStartEditRow;
    /// <inheritdoc/>
    function Tasks: TArray<string>;
    /// <inheritdoc/>
    procedure SetField(AIndex: Integer; AField: TAtlasStartEditField; const AValue: string);
    /// <inheritdoc/>
    function AddNew: Integer;
    /// <inheritdoc/>
    function Duplicate(AIndex: Integer): Integer;
    /// <inheritdoc/>
    function Remove(AIndex: Integer): Integer;
    /// <inheritdoc/>
    function Problem: TAtlasStartEditProblem;
    /// <inheritdoc/>
    function ProblemRow: Integer;
    /// <inheritdoc/>
    function Changed: Boolean;
    /// <summary>Die persönlichen Profile in der Reihenfolge der Zeilen: Namen und Pfade getrimmt, die Umgebung als
    /// Variablen.</summary>
    function Personal: TArray<TAtlasStartProfile>;
    /// <summary>Name des aktiven Profils AActive nach dem Bearbeiten: der neue, wenn das persönliche Profil
    /// umbenannt wurde, sonst AActive.</summary>
    function ActiveAfter(const AActive: string): string;
  end;

implementation

uses
  Atlas.Plugin.StartProfiles.LogFiles;

{ TAtlasStartEditModel }

constructor TAtlasStartEditModel.Create(const AEntries: TArray<TAtlasStartProfileEntry>;
  const ATasks: TArray<string>; const ANewName, ACopyFormat: string);
var
  mEntry: TAtlasStartProfileEntry;
begin
  inherited Create;
  FTasks := Copy(ATasks);
  FNewName := ANewName;
  FCopyFormat := ACopyFormat;
  FItems := nil;
  for mEntry in AEntries do
  begin
    FItems := FItems + [ItemOf(mEntry)];
  end;
end;

class function TAtlasStartEditModel.ItemOf(const AEntry: TAtlasStartProfileEntry): TItem;
begin
  Result := Default(TItem);
  Result.Name := AEntry.Profile.Name;
  Result.Parameters := AEntry.Profile.Parameters;
  Result.WorkingDir := AEntry.Profile.WorkingDir;
  Result.Host := AEntry.Profile.Host;
  Result.Environment := TAtlasStartProfiles.EncodeEnvironment(AEntry.Profile.Environment);
  Result.Before := AEntry.Profile.Before;
  Result.After := AEntry.Profile.After;
  Result.LogFiles := TAtlasStartLogFiles.Text(AEntry.Profile.LogFiles);
  Result.Team := AEntry.Source = TAtlasStartProfileSource.Team;
  Result.Original := AEntry.Profile.Name;
end;

function TAtlasStartEditModel.Count: Integer;
begin
  Result := Length(FItems);
end;

function TAtlasStartEditModel.Tasks: TArray<string>;
begin
  Result := Copy(FTasks);
end;

function TAtlasStartEditModel.TaskMissing(const AName: string): Boolean;
var
  mTask: string;
begin
  Result := Trim(AName) <> '';
  for mTask in FTasks do
  begin
    if SameText(mTask, Trim(AName)) then
    begin
      Result := False;
    end;
  end;
end;

function TAtlasStartEditModel.TakenBy(const AName: string; AExcept: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(FItems) do
  begin
    if (mIndex <> AExcept) and SameText(Trim(FItems[mIndex].Name), Trim(AName)) then
    begin
      Result := True;
    end;
  end;
end;

function TAtlasStartEditModel.ProblemOf(AIndex: Integer): TAtlasStartEditProblem;
begin
  Result := TAtlasStartEditProblem.None;
  // Ein gemeinsames Profil lässt sich hier nicht ändern, also auch nicht verbessern.
  if FItems[AIndex].Team then
  begin
    Exit;
  end;
  if Trim(FItems[AIndex].Name) = '' then
  begin
    Result := TAtlasStartEditProblem.EmptyName;
  end
  else if TakenBy(FItems[AIndex].Name, AIndex) then
  begin
    Result := TAtlasStartEditProblem.DuplicateName;
  end
  else if not TAtlasStartProfiles.ValidEnvironment(FItems[AIndex].Environment) then
  begin
    Result := TAtlasStartEditProblem.BadEnvironment;
  end;
end;

function TAtlasStartEditModel.Row(AIndex: Integer): TAtlasStartEditRow;
begin
  Result := Default(TAtlasStartEditRow);
  Result.Name := FItems[AIndex].Name;
  Result.Parameters := FItems[AIndex].Parameters;
  Result.WorkingDir := FItems[AIndex].WorkingDir;
  Result.Host := FItems[AIndex].Host;
  Result.Environment := FItems[AIndex].Environment;
  Result.Before := FItems[AIndex].Before;
  Result.After := FItems[AIndex].After;
  Result.LogFiles := FItems[AIndex].LogFiles;
  Result.Team := FItems[AIndex].Team;
  Result.BeforeMissing := TaskMissing(FItems[AIndex].Before);
  Result.AfterMissing := TaskMissing(FItems[AIndex].After);
  Result.Problem := ProblemOf(AIndex);
end;

procedure TAtlasStartEditModel.SetField(AIndex: Integer; AField: TAtlasStartEditField; const AValue: string);
begin
  if (AIndex < 0) or (AIndex > High(FItems)) or FItems[AIndex].Team then
  begin
    Exit;
  end;
  case AField of
    TAtlasStartEditField.Name:
      FItems[AIndex].Name := AValue;
    TAtlasStartEditField.Parameters:
      FItems[AIndex].Parameters := AValue;
    TAtlasStartEditField.WorkingDir:
      FItems[AIndex].WorkingDir := AValue;
    TAtlasStartEditField.Host:
      FItems[AIndex].Host := AValue;
    TAtlasStartEditField.Environment:
      FItems[AIndex].Environment := AValue;
    TAtlasStartEditField.Before:
      FItems[AIndex].Before := AValue;
    TAtlasStartEditField.After:
      FItems[AIndex].After := AValue;
    TAtlasStartEditField.LogFiles:
      FItems[AIndex].LogFiles := AValue;
  end;
  FChanged := True;
end;

function TAtlasStartEditModel.UniqueName(const ABase: string): string;
var
  mNumber: Integer;
begin
  Result := ABase;
  mNumber := 1;
  while TakenBy(Result, -1) do
  begin
    Inc(mNumber);
    Result := ABase + ' ' + IntToStr(mNumber);
  end;
end;

function TAtlasStartEditModel.Append(const AItem: TItem): Integer;
begin
  FItems := FItems + [AItem];
  FChanged := True;
  Result := High(FItems);
end;

function TAtlasStartEditModel.AddNew: Integer;
var
  mItem: TItem;
begin
  mItem := Default(TItem);
  mItem.Name := UniqueName(FNewName);
  Result := Append(mItem);
end;

function TAtlasStartEditModel.Duplicate(AIndex: Integer): Integer;
var
  mItem: TItem;
begin
  if (AIndex < 0) or (AIndex > High(FItems)) then
  begin
    Exit(-1);
  end;
  mItem := FItems[AIndex];
  mItem.Name := UniqueName(Format(FCopyFormat, [Trim(mItem.Name)]));
  mItem.Team := False;
  mItem.Original := '';
  Result := Append(mItem);
end;

function TAtlasStartEditModel.Remove(AIndex: Integer): Integer;
begin
  Result := AIndex;
  if (AIndex < 0) or (AIndex > High(FItems)) or FItems[AIndex].Team then
  begin
    Exit;
  end;
  Delete(FItems, AIndex, 1);
  FChanged := True;
  Result := AIndex;
  if Result > High(FItems) then
  begin
    Result := High(FItems);
  end;
end;

function TAtlasStartEditModel.ProblemRow: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FItems) do
  begin
    if ProblemOf(mIndex) <> TAtlasStartEditProblem.None then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasStartEditModel.Problem: TAtlasStartEditProblem;
var
  mRow: Integer;
begin
  Result := TAtlasStartEditProblem.None;
  mRow := ProblemRow;
  if mRow >= 0 then
  begin
    Result := ProblemOf(mRow);
  end;
end;

function TAtlasStartEditModel.Changed: Boolean;
begin
  Result := FChanged;
end;

function TAtlasStartEditModel.Personal: TArray<TAtlasStartProfile>;
var
  mItem: TItem;
  mProfile: TAtlasStartProfile;
begin
  Result := nil;
  for mItem in FItems do
  begin
    if mItem.Team then
    begin
      Continue;
    end;
    mProfile := Default(TAtlasStartProfile);
    mProfile.Name := Trim(mItem.Name);
    mProfile.Parameters := mItem.Parameters;
    mProfile.WorkingDir := Trim(mItem.WorkingDir);
    mProfile.Host := Trim(mItem.Host);
    mProfile.Environment := TAtlasStartProfiles.DecodeEnvironment(mItem.Environment);
    mProfile.Before := Trim(mItem.Before);
    mProfile.After := Trim(mItem.After);
    mProfile.LogFiles := TAtlasStartLogFiles.Parse(mItem.LogFiles);
    Result := Result + [mProfile];
  end;
end;

function TAtlasStartEditModel.ActiveAfter(const AActive: string): string;
var
  mItem: TItem;
begin
  Result := AActive;
  for mItem in FItems do
  begin
    if not mItem.Team and (mItem.Original <> '') and SameText(mItem.Original, AActive) then
    begin
      Exit(Trim(mItem.Name));
    end;
  end;
end;

end.
