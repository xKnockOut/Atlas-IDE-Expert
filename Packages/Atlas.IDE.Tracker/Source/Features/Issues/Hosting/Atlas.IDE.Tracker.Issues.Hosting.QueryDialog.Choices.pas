/// <summary>Entscheidungen des Dialogs „Abfrage bearbeiten“ ohne Fenster: Vorlagen zur Verbindung und Text zum
/// Ergebnis.</summary>
/// <remarks>
/// - Vorlagen je Anbieter der gewählten Verbindung (ohne Verbindung: aller Verbindungen), bei YouTrack in der erkannten
///   Sprache, sonst Deutsch und Englisch.
/// - ResultText: Meldung zur Ursache, Tipp auf die deutsche Vorlage und die tatsächlich gesendete Abfrage; nie das
///   Token.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Choices;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Contract.Templates;

type
  /// <summary>Vorlagen und Texte des Dialogs; ohne eigenen Zustand.</summary>
  TAtlasQueryDialogChoices = class
  private
    /// <summary>AProvider in die Liste; bei verschiedenen Sprachen desselben Anbieters gelten alle Vorlagen.</summary>
    class procedure AddProvider(var AProviders, ALanguages: TArray<string>; const AProvider, ALanguage: string);
      static;
    /// <summary>Zeile zu AResult mit Treffern: Zahl, Dauer und erste Kennungen, bei More „mehr als“.</summary>
    class function FoundLine(const AResult: TAtlasTrackerQueryTestResult): string; static;
    /// <summary>Zeile zur Ursache von AResult.</summary>
    class function OutcomeLine(const AResult: TAtlasTrackerQueryTestResult): string; static;
  public
    /// <summary>Text zum Ergebnis: Ursache, Tipp, gesendete Abfrage.</summary>
    class function ResultText(const AResult: TAtlasTrackerQueryTestResult; const AConnectionName: string): string;
      static;
    /// <summary>„YouTrack · Mir zugewiesen (Deutsch)“; GitHub ohne Sprache.</summary>
    class function TemplateCaption(const ATemplate: TAtlasTrackerTemplate): string; static;
    /// <summary>Vorlagen aus ATexts zur Verbindung AChoice (0 = alle, sonst Index + 1 in AConnections).</summary>
    class function TemplatesFor(const ATexts: IAtlasTrackerSettingsTexts;
      const AConnections: TArray<TAtlasTrackerConnection>; AChoice: Integer): TArray<TAtlasTrackerTemplate>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cGitHubCaption = 'GitHub';
  cYouTrackCaption = 'YouTrack';

{ TAtlasQueryDialogChoices }

class procedure TAtlasQueryDialogChoices.AddProvider(var AProviders, ALanguages: TArray<string>;
  const AProvider, ALanguage: string);
var
  mOther: Integer;
begin
  for mOther := 0 to High(AProviders) do
  begin
    if SameText(AProviders[mOther], AProvider) then
    begin
      // Verschiedene Sprachen beim selben Anbieter: alle Vorlagen.
      if not SameText(ALanguages[mOther], ALanguage) then
      begin
        ALanguages[mOther] := '';
      end;
      Exit;
    end;
  end;
  AProviders := AProviders + [AProvider];
  ALanguages := ALanguages + [ALanguage];
end;

class function TAtlasQueryDialogChoices.FoundLine(const AResult: TAtlasTrackerQueryTestResult): string;
var
  mText: TAtlasQueryDialogTextId;
begin
  mText := TAtlasQueryDialogTextId.Found;
  if AResult.More then
  begin
    mText := TAtlasQueryDialogTextId.FoundMore;
  end;
  Result := TAtlasQueryDialogStrings.Fmt(mText, [AResult.Count, AResult.ElapsedMs, string.Join(', ', AResult.Keys)]);
end;

class function TAtlasQueryDialogChoices.OutcomeLine(const AResult: TAtlasTrackerQueryTestResult): string;
begin
  case AResult.Outcome of
    TAtlasTrackerQueryOutcome.Found:
      Result := FoundLine(AResult);
    TAtlasTrackerQueryOutcome.Empty:
      Result := TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Empty, [AResult.ElapsedMs]);
    TAtlasTrackerQueryOutcome.NoToken:
      Result := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.NoToken);
    TAtlasTrackerQueryOutcome.NotConfigured:
      Result := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.NotConfigured);
    TAtlasTrackerQueryOutcome.Rejected:
      Result := TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Rejected, [AResult.HttpStatus]);
    TAtlasTrackerQueryOutcome.ProjectUnknown:
      Result := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.ProjectUnknown);
    TAtlasTrackerQueryOutcome.QueryRejected:
      Result := TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.QueryRejected, [AResult.HttpStatus,
        AResult.TrackerMessage]);
    TAtlasTrackerQueryOutcome.Unreadable:
      Result := TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Unreadable, [AResult.HttpStatus]);
    TAtlasTrackerQueryOutcome.ServerError:
      Result := TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.ServerError, [AResult.HttpStatus]);
    TAtlasTrackerQueryOutcome.RateLimited:
      Result := TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.RateLimited, [AResult.HttpStatus]);
  else
    Result := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Unreachable);
  end;
end;

class function TAtlasQueryDialogChoices.ResultText(const AResult: TAtlasTrackerQueryTestResult;
  const AConnectionName: string): string;
var
  mLines: TArray<string>;
begin
  mLines := [OutcomeLine(AResult)];
  if AResult.SuggestedQuery <> '' then
  begin
    mLines := mLines + [TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.TipGerman, [AResult.SuggestedQuery])];
  end;
  if AResult.SentQuery <> '' then
  begin
    mLines := mLines + [TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Sent,
      [AConnectionName, AResult.SentQuery])];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

class function TAtlasQueryDialogChoices.TemplateCaption(const ATemplate: TAtlasTrackerTemplate): string;
var
  mProvider, mKind: string;
begin
  if ATemplate.Provider = TAtlasTrackerTarget.cGitHub then
  begin
    mProvider := cGitHubCaption;
  end
  else
  begin
    mProvider := cYouTrackCaption;
  end;
  case ATemplate.Kind of
    TAtlasTrackerTemplateKind.CurrentSprint:
      mKind := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.TemplateCurrentSprint);
    TAtlasTrackerTemplateKind.CreatedByMe:
      mKind := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.TemplateCreatedByMe);
    TAtlasTrackerTemplateKind.RecentlyChanged:
      mKind := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.TemplateRecentlyChanged);
    TAtlasTrackerTemplateKind.Watched:
      mKind := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.TemplateWatched);
    TAtlasTrackerTemplateKind.Mentioned:
      mKind := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.TemplateMentioned);
  else
    mKind := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueryDefault);
  end;
  Result := mProvider + ' · ' + mKind;
  // GitHub kennt nur englische Suchbegriffe; die Sprache zu nennen hilft nur bei YouTrack.
  if ATemplate.Provider = TAtlasTrackerTarget.cGitHub then
  begin
    Exit;
  end;
  if ATemplate.Language = TAtlasTrackerTemplate.cGerman then
  begin
    Result := Result + ' (' + TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.LanguageGerman) + ')';
  end
  else
  begin
    Result := Result + ' (' + TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.LanguageEnglish) + ')';
  end;
end;

class function TAtlasQueryDialogChoices.TemplatesFor(const ATexts: IAtlasTrackerSettingsTexts;
  const AConnections: TArray<TAtlasTrackerConnection>; AChoice: Integer): TArray<TAtlasTrackerTemplate>;
var
  mProviders: TArray<string>;
  mLanguages: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mProviders := nil;
  mLanguages := nil;
  if (AChoice >= 1) and (AChoice <= Length(AConnections)) then
  begin
    AddProvider(mProviders, mLanguages, AConnections[AChoice - 1].Provider, AConnections[AChoice - 1].Language);
  end
  else
  begin
    for mIndex := 0 to High(AConnections) do
    begin
      AddProvider(mProviders, mLanguages, AConnections[mIndex].Provider, AConnections[mIndex].Language);
    end;
  end;
  // Ohne Verbindung: alle Vorlagen beider Anbieter.
  if Length(mProviders) = 0 then
  begin
    mProviders := TArray<string>.Create(TAtlasTrackerTarget.cYouTrack, TAtlasTrackerTarget.cGitHub);
    mLanguages := TArray<string>.Create('', '');
  end;
  for mIndex := 0 to High(mProviders) do
  begin
    Result := Result + ATexts.Templates(mProviders[mIndex], mLanguages[mIndex]);
  end;
end;

end.
