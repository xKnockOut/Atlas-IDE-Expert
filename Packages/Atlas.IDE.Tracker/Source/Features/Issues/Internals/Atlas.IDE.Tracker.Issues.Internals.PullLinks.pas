/// <summary>Adressen von Pull Requests aus der Antwort eines Trackers: prüfen, vergleichen, Nummer lesen.</summary>
/// <remarks>
/// Pull Requests aus der VCS-Anbindung eines Trackers (YouTrack, #2456) bringen ihre Adresse mit. Sie wird nur
/// dann zum Link im Reiter „Entwicklung“, wenn sie mit https zu einem bekannten Server führt: github.com,
/// gitlab.com, bitbucket.org oder ein Server, den der Benutzer als Tracker eingetragen hat. Verglichen werden
/// Schema, Rechner und Port als Ganzes, daher zählen weder Unterdomänen noch ein bekannter Name an anderer Stelle
/// der Adresse. Seiten, die Atlas selbst aus der eingetragenen Adresse bildet (GitHub), sind davon nicht betroffen;
/// GitHub Enterprise über http behält so seinen Link.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.PullLinks;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Adressen von Pull Requests aus der Antwort eines Trackers prüfen und vergleichen (#2456).</summary>
  TAtlasTrackerPullLinks = class
  public const
    /// <summary>Längere Adressen werden kein Link.</summary>
    cMaxUrl = 2000;
  public
    /// <summary>Server, zu denen ein Link führen darf: github.com, gitlab.com, bitbucket.org, dazu die Server von
    /// AOwn und ATargets; nur https, ohne Doppelte.</summary>
    class function Servers(const AOwn: TAtlasTrackerTarget; const ATargets: TArray<TAtlasTrackerTarget>):
      TArray<string>; static;
    /// <summary>AUrl, wenn sie zu einem Server aus AServers führt, sonst ''.</summary>
    class function SafePage(const AUrl: string; const AServers: TArray<string>): string; static;
    /// <summary>ADevelopment mit geprüften Seiten; ohne PullSource unverändert.</summary>
    class function Checked(const ADevelopment: TAtlasTrackerDevelopment; const AServers: TArray<string>):
      TAtlasTrackerDevelopment; static;
    /// <summary>Nummer aus „/pull/12“, „/merge_requests/12“ oder „/pull-requests/12“; 0 ohne. Nur zur Anzeige, der
    /// Server ist egal.</summary>
    class function NumberOf(const AUrl: string): Integer; static;
    /// <summary>AUrl zum Vergleichen: klein, ohne Leerraum außen und ohne „/“ am Ende.</summary>
    class function MergeKey(const AUrl: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.Chars;

const
  cHttps = 'https://';
  /// <summary>Server der großen Anbieter, die YouTrack anbindet.</summary>
  cPublicServers: array[0..2] of string = ('https://github.com', 'https://gitlab.com', 'https://bitbucket.org');
  /// <summary>Was in der Adresse vor der Nummer steht: GitHub, GitLab, Bitbucket.</summary>
  cNumberMarks: array[0..2] of string = ('/pull/', '/merge_requests/', '/pull-requests/');
  /// <summary>Höchstens so viele Stellen hat eine Nummer; mehr passt nicht sicher in Integer.</summary>
  cMaxDigits = 9;
  /// <summary>Druckbares ASCII ohne Zeichen, mit denen eine Adresse aus ihrem Zusammenhang ausbricht.</summary>
  cUrlChars = [#33..#126] - ['"', '''', '<', '>', '\', '`'];

/// <summary>Server von AUrl („https://rechner:port“, klein); '' bei anderem Schema oder mit Benutzer.</summary>
function ServerOf(const AUrl: string): string;
begin
  Result := TAtlasTrackerTarget.Create('', AUrl, '', '').Server;
end;

{ TAtlasTrackerPullLinks }

class function TAtlasTrackerPullLinks.Servers(const AOwn: TAtlasTrackerTarget;
  const ATargets: TArray<TAtlasTrackerTarget>): TArray<string>;
var
  mServer: string;
  mTarget: TAtlasTrackerTarget;
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := nil;
  for mServer in cPublicServers do
  begin
    Result := Result + [mServer];
  end;
  mTargets := TArray<TAtlasTrackerTarget>.Create(AOwn) + ATargets;
  for mTarget in mTargets do
  begin
    mServer := mTarget.Server;
    if StartsStr(cHttps, mServer) and not MatchStr(mServer, Result) then
    begin
      Result := Result + [mServer];
    end;
  end;
end;

class function TAtlasTrackerPullLinks.SafePage(const AUrl: string; const AServers: TArray<string>): string;
begin
  Result := '';
  if (AUrl <> '') and (Length(AUrl) <= cMaxUrl) and (TTextChars.RunEnd(AUrl, 1, cUrlChars) > Length(AUrl)) and
    MatchStr(ServerOf(AUrl), AServers) then
  begin
    Result := AUrl;
  end;
end;

class function TAtlasTrackerPullLinks.Checked(const ADevelopment: TAtlasTrackerDevelopment;
  const AServers: TArray<string>): TAtlasTrackerDevelopment;
var
  mIndex: Integer;
begin
  Result := ADevelopment;
  if ADevelopment.PullSource = '' then
  begin
    Exit;
  end;
  // Die Zuweisung des Records teilt das Array: eigene Kopie, sonst ändert sich die Eingabe mit.
  Result.Pulls := Copy(ADevelopment.Pulls);
  for mIndex := 0 to High(Result.Pulls) do
  begin
    Result.Pulls[mIndex].Page := SafePage(Result.Pulls[mIndex].Page, AServers);
  end;
end;

class function TAtlasTrackerPullLinks.NumberOf(const AUrl: string): Integer;
var
  mUrl, mMark: string;
  mIndex, mStart, mEnd: Integer;
begin
  Result := 0;
  mUrl := LowerCase(AUrl);
  mStart := 0;
  // Von allen Mustern gilt das letzte: Auch ein Besitzer, eine Gruppe oder ein Repository kann „pull“ heißen, bei
  // jedem Anbieter.
  for mMark in cNumberMarks do
  begin
    mIndex := mUrl.LastIndexOf(mMark);
    if mIndex >= 0 then
    begin
      mStart := Max(mStart, mIndex + Length(mMark) + 1);
    end;
  end;
  if mStart = 0 then
  begin
    Exit;
  end;
  mEnd := TTextChars.RunEnd(mUrl, mStart, ['0'..'9']);
  if (mEnd - mStart > cMaxDigits) or not TryStrToInt(Copy(mUrl, mStart, mEnd - mStart), Result) then
  begin
    Result := 0;
  end;
end;

class function TAtlasTrackerPullLinks.MergeKey(const AUrl: string): string;
begin
  Result := LowerCase(Trim(AUrl)).TrimRight(['/']);
end;

end.
