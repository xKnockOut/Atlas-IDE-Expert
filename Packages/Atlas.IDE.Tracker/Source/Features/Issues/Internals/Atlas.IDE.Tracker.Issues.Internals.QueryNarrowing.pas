/// <summary>Gesendeter Suchtext der gewählten Abfrage und Eingrenzen durch einen Zusatzfilter.</summary>
/// <remarks>
/// „Meine Issues“ kann die gewählte Abfrage vorübergehend eingrenzen (Zeile
/// „Zusätzlich filtern“, #2438). YouTrack bindet „und“ stärker als „oder“ und
/// verbindet gleiche Felder mit „oder“; das Zusammensetzen übernimmt dort
/// TAtlasYouTrackQueryText. GitHub verbindet alle Teile mit „und“.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.QueryNarrowing;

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
    /// <summary>Zusatzfilter AExtra beim Anbieter AProvider um APart ergänzt (#3803); unverändert, wenn er APart schon
    /// verlangt, nur APart ohne AExtra.</summary>
    class function Added(const AProvider, AExtra, APart: string): string; static;
    /// <summary>Beispiel für AFilter beim Anbieter AProvider ("youtrack"); gilt in jeder Oberflächensprache.</summary>
    class function Example(const AProvider: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Templates,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText;

const
  /// <summary>Beispiel in der Suchsprache von YouTrack.</summary>
  cExampleYouTrack = 'tag: Release';
  /// <summary>Beispiel in der Suchsprache von GitHub.</summary>
  cExampleGitHub = 'label:bug';

/// <summary>Sucht der Anbieter AProvider in der Sprache von YouTrack?</summary>
function IsYouTrack(const AProvider: string): Boolean;
begin
  Result := SameText(AProvider, TAtlasYouTrackApi.cProviderName);
end;

/// <summary>AQuery beim Anbieter AProvider zusätzlich auf AFilter eingegrenzt.</summary>
function Joined(const AProvider, AQuery, AFilter: string): string;
begin
  if IsYouTrack(AProvider) then
  begin
    Result := TAtlasYouTrackQueryText.Narrowed(AQuery, AFilter);
  end
  else
  begin
    Result := Trim(AQuery + ' ' + AFilter);
  end;
end;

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
  Result := Joined(ATarget.Provider, SentText(AProvider, ATarget), mFilter);
end;

class function TAtlasQueryNarrowing.Added(const AProvider, AExtra, APart: string): string;
begin
  Result := Trim(AExtra);
  if IsYouTrack(AProvider) then
  begin
    // Eine Sortierung im Zusatzfilter zählt nicht; zusammengesetzt stünde sie vorn und machte alles dahinter
    // unwirksam.
    Result := TAtlasYouTrackQueryText.WithoutSort(Result);
  end;
  if Result = '' then
  begin
    Result := APart;
  end
  else if not TAtlasYouTrackQueryText.Demands(Result, APart, IsYouTrack(AProvider)) then
  begin
    Result := Joined(AProvider, Result, APart);
  end;
end;

class function TAtlasQueryNarrowing.Example(const AProvider: string): string;
begin
  Result := cExampleGitHub;
  if IsYouTrack(AProvider) then
  begin
    Result := cExampleYouTrack;
  end;
end;

end.
