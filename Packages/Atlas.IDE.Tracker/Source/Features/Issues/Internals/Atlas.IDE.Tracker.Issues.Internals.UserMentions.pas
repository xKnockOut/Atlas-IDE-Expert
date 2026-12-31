/// <summary>Erwähnungen eines Benutzers („@anmeldename“) in Kommentaren und Beschreibungen, ohne VCL und Netz.
/// </summary>
/// <remarks>
/// Erwähnungen (#2461):
/// - „@“ und der Anmeldename, ohne Groß-/Kleinschreibung; davor kein Buchstabe und keine Ziffer (E-Mail-Adressen),
///   danach nichts, was den Namen verlängert („@anna.b“ meint nicht „anna“, „@anna.“ am Satzende schon).
/// - Code (Blöcke und Stellen in Backticks) und Adressen zählen nicht: weder die von Links und Bildern noch nackte
///   („https://medium.com/@anna“).
/// Nicht zu verwechseln mit Atlas.IDE.Tracker.Issues.Internals.Mentions: Dort nennt ein Issue Units.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.UserMentions;

interface

type
  /// <summary>Sucht „@anmeldename“ in Texten des Trackers.</summary>
  TAtlasUserMentions = class
  public
    /// <summary>True, wenn AText (Markdown) den Benutzer mit dem Anmeldenamen ALogin erwähnt; mit leerem ALogin
    /// nie.</summary>
    class function Has(const AText, ALogin: string): Boolean; static;
    /// <summary>True, wenn erst ANew den Benutzer erwähnt und AOld noch nicht (bearbeiteter Text).</summary>
    class function Added(const AOld, ANew, ALogin: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Markdown.Doc;

const
  cSign = '@';

/// <summary>True, wenn AText bei AIndex den Anmeldenamen verlängert: Buchstabe, Ziffer, „_“ oder „-“, auch nach
/// einem Punkt oder „@“ dazwischen.</summary>
function Continues(const AText: string; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AIndex;
  if (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['.', cSign]) then
  begin
    Inc(mIndex);
  end;
  Result := (mIndex <= Length(AText)) and (AText[mIndex].IsLetterOrDigit or CharInSet(AText[mIndex], ['_', '-']));
end;

/// <summary>True, wenn der einfache Text AText die Erwähnung ANeedle („@anna“, klein) enthält.</summary>
function InPlainText(const AText, ANeedle: string): Boolean;
var
  mText: string;
  mPos: Integer;
begin
  Result := False;
  mText := AText.ToLower;
  mPos := Pos(ANeedle, mText);
  while (mPos > 0) and not Result do
  begin
    Result := ((mPos = 1) or not mText[mPos - 1].IsLetterOrDigit) and not Continues(mText, mPos + Length(ANeedle));
    mPos := PosEx(ANeedle, mText, mPos + 1);
  end;
end;

/// <summary>True, wenn der Lauf ARun nur eine Adresse zeigt: nackt, in spitzen Klammern oder ohne eigenen Linktext.
/// </summary>
function IsAddress(const ARun: TAtlasDocRun): Boolean;
begin
  Result := (ARun.Kind = TAtlasDocRunKind.Link) and SameText(ARun.Text, ARun.Target);
end;

{ TAtlasUserMentions }

class function TAtlasUserMentions.Has(const AText, ALogin: string): Boolean;
var
  mNeedle: string;
  mRun: TAtlasDocRun;
begin
  Result := False;
  mNeedle := cSign + Trim(ALogin).ToLower;
  // Die meisten Texte erwähnen niemanden: erst suchen, dann zerlegen.
  if (mNeedle = cSign) or (Pos(mNeedle, AText.ToLower) = 0) then
  begin
    Exit;
  end;
  for mRun in TAtlasMarkdown.TextRuns(AText) do
  begin
    if not IsAddress(mRun) and InPlainText(mRun.Text, mNeedle) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasUserMentions.Added(const AOld, ANew, ALogin: string): Boolean;
begin
  Result := Has(ANew, ALogin) and not Has(AOld, ALogin);
end;

end.
