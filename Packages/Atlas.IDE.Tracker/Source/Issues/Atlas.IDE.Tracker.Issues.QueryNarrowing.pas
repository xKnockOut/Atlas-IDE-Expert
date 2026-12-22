/// <summary>Gesendeter Suchtext der gewählten Abfrage und Eingrenzen durch einen Zusatzfilter.</summary>
/// <remarks>
/// „Meine Issues“ kann die gewählte Abfrage vorübergehend eingrenzen (Zeile
/// „Zusätzlich filtern“, #2438). YouTrack bindet „und“ stärker als „oder“ und
/// verbindet gleiche Felder mit „oder“; das Zusammensetzen übernimmt dort
/// TAtlasYouTrackQueryText. GitHub verbindet alle Teile mit „und“.</remarks>
unit Atlas.IDE.Tracker.Issues.QueryNarrowing;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Setzt den Suchtext von „Meine Issues“ zusammen.</summary>
  TAtlasQueryNarrowing = class
  public
    /// <summary>Text, den AProvider für ATarget sendet: dessen Abfrage, sonst die Vorgabe in der Sprache des
    /// Servers; '' ohne Anbieter oder Projekt.</summary>
    class function SentText(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): string;
      static;
    /// <summary>Abfrage von ATarget zusätzlich auf AFilter eingegrenzt; ohne AFilter unverändert.</summary>
    class function Narrowed(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AFilter: string): string; static;
    /// <summary>Beispiel für AFilter beim Anbieter AProvider ("youtrack"); gilt in jeder Oberflächensprache.</summary>
    class function Example(const AProvider: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Templates,
  Atlas.IDE.Tracker.Issues.YouTrackApi,
  Atlas.IDE.Tracker.Issues.YouTrackQueryText;

const
  /// <summary>Beispiel in der Suchsprache von YouTrack.</summary>
  cExampleYouTrack = 'tag: Release';
  /// <summary>Beispiel in der Suchsprache von GitHub.</summary>
  cExampleGitHub = 'label:bug';

{ TAtlasQueryNarrowing }

class function TAtlasQueryNarrowing.SentText(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): string;
begin
  Result := ATarget.Query;
  if (Result <> '') or (AProvider = nil) or not ATarget.Configured then
  begin
    Exit;
  end;
  Result := TAtlasTrackerTemplates.DefaultQuery(AProvider.Name, ATarget.Language);
  if Result = '' then
  begin
    Result := AProvider.DefaultQuery;
  end;
end;

class function TAtlasQueryNarrowing.Narrowed(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AFilter: string): string;
var
  mFilter: string;
begin
  mFilter := Trim(AFilter);
  if mFilter = '' then
  begin
    Exit(ATarget.Query);
  end;
  Result := SentText(AProvider, ATarget);
  if SameText(ATarget.Provider, TAtlasYouTrackApi.cProviderName) then
  begin
    Result := TAtlasYouTrackQueryText.Narrowed(Result, mFilter);
  end
  else
  begin
    Result := Trim(Result + ' ' + mFilter);
  end;
end;

class function TAtlasQueryNarrowing.Example(const AProvider: string): string;
begin
  Result := cExampleGitHub;
  if SameText(AProvider, TAtlasYouTrackApi.cProviderName) then
  begin
    Result := cExampleYouTrack;
  end;
end;

end.
