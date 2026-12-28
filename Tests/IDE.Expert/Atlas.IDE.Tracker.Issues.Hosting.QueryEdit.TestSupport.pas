/// <summary>Hilfe beim Tippen mit festen Antworten für die Tests der Eingabefelder (#2438).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Antwortet im selben Aufruf wie ein YouTrack mit wenigen Werten: Vorschläge beginnen mit dem, was vor
  /// der Einfügemarke steht, und ersetzen das ganze Wort.</summary>
  TFakeQueryAssist = class(TInterfacedObject, IAtlasQueryAssist)
  private
    /// <summary>Zurückgehaltene Antworten.</summary>
    FWaiting: TArray<TProc>;
    /// <summary>Antwort zu AText mit Einfügemarke ACaret.</summary>
    function AnswerTo(const AText: string; ACaret: Integer): TAtlasQueryAnswer;
    /// <summary>Gibt AAnswer an ADone.</summary>
    function Delivery(const AAnswer: TAtlasQueryAnswer; const ADone: TAtlasQueryAnswerProc): TProc;
  public
    /// <summary>Werte, die der Tracker kennt.</summary>
    Options: TArray<string>;
    /// <summary>Wörter, die er nicht versteht.</summary>
    Unknown: TArray<string>;
    /// <summary>Gestellte Fragen als „Text^Einfügemarke“, je mit Semikolon.</summary>
    Questions: string;
    /// <summary>Projekte der gefragten Tracker, je mit Semikolon.</summary>
    Projects: string;
    /// <summary>Zuletzt gefragter Tracker.</summary>
    LastTarget: TAtlasTrackerTarget;
    /// <summary>Anzahl der Abbrüche.</summary>
    Cancels: Integer;
    /// <summary>Antworten zurückhalten, bis Release kommt.</summary>
    Held: Boolean;
    { IAtlasQueryAssist }
    /// <inheritdoc/>
    procedure Ask(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer;
      const ADone: TAtlasQueryAnswerProc);
    /// <inheritdoc/>
    procedure Cancel;
    /// <summary>Gibt die zurückgehaltenen Antworten weiter, auch die abgebrochener Fragen.</summary>
    procedure Release;
  end;

/// <summary>Vorgaben als Einstellungen, issues.queryAssist auf AOn.</summary>
procedure UseQueryAssist(AOn: Boolean);
/// <summary>Führt die Hintergrundarbeiten AWork der Reihe nach aus; neue, die dabei dazukommen, bleiben liegen.
/// </summary>
procedure RunTestWork(var AWork: TArray<TProc>);

implementation

uses
  System.StrUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Tests.FixedSettings;

procedure UseQueryAssist(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesQueryAssist', AOn);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure RunTestWork(var AWork: TArray<TProc>);
var
  mWork: TArray<TProc>;
  mIndex: Integer;
begin
  mWork := AWork;
  AWork := nil;
  for mIndex := 0 to High(mWork) do
  begin
    mWork[mIndex]();
  end;
end;

{ TFakeQueryAssist }

function TFakeQueryAssist.AnswerTo(const AText: string; ACaret: Integer): TAtlasQueryAnswer;
var
  mStart, mFinish, mPlace: Integer;
  mWord: string;
begin
  Result := TAtlasQueryAnswer.None(AText, ACaret);
  mStart := ACaret;
  while (mStart > 0) and (AText[mStart] <> ' ') do
  begin
    Dec(mStart);
  end;
  mFinish := ACaret;
  while (mFinish < Length(AText)) and (AText[mFinish + 1] <> ' ') do
  begin
    Inc(mFinish);
  end;
  for mWord in Options do
  begin
    if (mStart = ACaret) or StartsText(Copy(AText, mStart + 1, ACaret - mStart), mWord) then
    begin
      Result.Suggestions := Result.Suggestions + [TAtlasQuerySuggestion.Create(mWord, 'Wert',
        TAtlasQueryRange.Create(mStart, mFinish - mStart))];
    end;
  end;
  for mWord in Unknown do
  begin
    mPlace := Pos(mWord, AText);
    if mPlace > 0 then
    begin
      Result.Errors := Result.Errors + [TAtlasQueryRange.Create(mPlace - 1, Length(mWord))];
    end;
  end;
end;

function TFakeQueryAssist.Delivery(const AAnswer: TAtlasQueryAnswer; const ADone: TAtlasQueryAnswerProc): TProc;
var
  mAnswer: TAtlasQueryAnswer;
  mDone: TAtlasQueryAnswerProc;
begin
  mAnswer := AAnswer;
  mDone := ADone;
  Result :=
    procedure
    begin
      mDone(mAnswer);
    end;
end;

procedure TFakeQueryAssist.Ask(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer;
  const ADone: TAtlasQueryAnswerProc);
begin
  Questions := Questions + Format('%s^%d;', [AText, ACaret]);
  Projects := Projects + ATarget.Project + ';';
  LastTarget := ATarget;
  if Held then
  begin
    SetLength(FWaiting, Length(FWaiting) + 1);
    FWaiting[High(FWaiting)] := Delivery(AnswerTo(AText, ACaret), ADone);
  end
  else
  begin
    ADone(AnswerTo(AText, ACaret));
  end;
end;

procedure TFakeQueryAssist.Cancel;
begin
  Inc(Cancels);
end;

procedure TFakeQueryAssist.Release;
var
  mWaiting: TArray<TProc>;
  mIndex: Integer;
begin
  mWaiting := FWaiting;
  FWaiting := nil;
  for mIndex := 0 to High(mWaiting) do
  begin
    mWaiting[mIndex]();
  end;
end;

end.
