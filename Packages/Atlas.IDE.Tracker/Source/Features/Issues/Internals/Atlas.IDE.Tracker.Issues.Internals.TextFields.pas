/// <summary>Textfelder eines Issues (#3640): welche gezeigt werden, welche Akzeptanzkriterien sind und wie weit sie
/// erledigt sind.</summary>
/// <remarks>
/// YouTrack-Projekte haben eigene Felder vom Typ Text („Akzeptanzkriterien“, „Testanleitung“). Die Namen sind je
/// Projekt frei; welche Felder Akzeptanzkriterien sind, sagt deshalb issues.acceptanceFields. Namen gelten ohne
/// Groß-/Kleinschreibung und ohne Leerzeichen am Rand. Ohne VCL und Netz.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TextFields;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Markdown.Contract;

type
  /// <summary>Auswahl und Fortschritt der Textfelder.</summary>
  TAtlasIssueTextFields = class
  public
    /// <summary>Steht AName in ANames?</summary>
    class function IsNamed(const AName: string; const ANames: TArray<string>): Boolean; static;
    /// <summary>AFields ohne leere und ohne die in AHidden genannten, in derselben Reihenfolge.</summary>
    class function Visible(const AFields: TArray<TAtlasTrackerTextField>; const AHidden: TArray<string>):
      TArray<TAtlasTrackerTextField>; static;
    /// <summary>AFields, die nach ANames Akzeptanzkriterien sind.</summary>
    class function Acceptance(const AFields: TArray<TAtlasTrackerTextField>; const ANames: TArray<string>):
      TArray<TAtlasTrackerTextField>; static;
    /// <summary>Aufgabenpunkte aller AFields zusammen.</summary>
    class function Progress(const AFields: TArray<TAtlasTrackerTextField>): TAtlasChecklistProgress; static;
    /// <summary>Text des Felds AName; False, wenn es fehlt.</summary>
    class function Find(const AFields: TArray<TAtlasTrackerTextField>; const AName: string; out AText: string):
      Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Markdown.Checklist;

{ TAtlasIssueTextFields }

class function TAtlasIssueTextFields.IsNamed(const AName: string; const ANames: TArray<string>): Boolean;
var
  mName, mWanted: string;
begin
  Result := False;
  mWanted := Trim(AName);
  if mWanted = '' then
  begin
    Exit;
  end;
  for mName in ANames do
  begin
    if AnsiSameText(Trim(mName), mWanted) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasIssueTextFields.Visible(const AFields: TArray<TAtlasTrackerTextField>;
  const AHidden: TArray<string>): TArray<TAtlasTrackerTextField>;
var
  mField: TAtlasTrackerTextField;
begin
  Result := nil;
  for mField in AFields do
  begin
    if (Trim(mField.Text) <> '') and not IsNamed(mField.Name, AHidden) then
    begin
      Result := Result + [mField];
    end;
  end;
end;

class function TAtlasIssueTextFields.Acceptance(const AFields: TArray<TAtlasTrackerTextField>;
  const ANames: TArray<string>): TArray<TAtlasTrackerTextField>;
var
  mField: TAtlasTrackerTextField;
begin
  Result := nil;
  for mField in AFields do
  begin
    if IsNamed(mField.Name, ANames) then
    begin
      Result := Result + [mField];
    end;
  end;
end;

class function TAtlasIssueTextFields.Progress(const AFields: TArray<TAtlasTrackerTextField>): TAtlasChecklistProgress;
var
  mField: TAtlasTrackerTextField;
  mPart: TAtlasChecklistProgress;
  mDone, mTotal: Integer;
begin
  mDone := 0;
  mTotal := 0;
  for mField in AFields do
  begin
    mPart := TAtlasChecklist.Progress(mField.Text);
    Inc(mDone, mPart.Done);
    Inc(mTotal, mPart.Total);
  end;
  Result := TAtlasChecklistProgress.Create(mDone, mTotal);
end;

class function TAtlasIssueTextFields.Find(const AFields: TArray<TAtlasTrackerTextField>; const AName: string;
  out AText: string): Boolean;
var
  mField: TAtlasTrackerTextField;
begin
  AText := '';
  Result := False;
  for mField in AFields do
  begin
    if IsNamed(mField.Name, TArray<string>.Create(AName)) then
    begin
      AText := mField.Text;
      Exit(True);
    end;
  end;
end;

end.
