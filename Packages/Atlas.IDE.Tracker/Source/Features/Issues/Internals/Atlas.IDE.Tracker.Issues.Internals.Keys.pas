/// <summary>Kennungen von Issues aus Eingaben („ATL-12“, „#753“, „753“, Adresse), ohne VCL und Netz (#1279,
/// #2135).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.Keys;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Links;

type
  /// <summary>Kennungen aus Eingaben, je Tracker.</summary>
  TAtlasTrackerKeys = record
  public
    /// <summary>Kennung aus einer Eingabe ("ATL-12", "#753", "753", Adresse eines Issues); '' ungültig.
    /// </summary>
    class function KeyOf(const AProvider, AInput: string): string; static;
    /// <summary>Beispiel für die Eingabe: GitHub "#753", sonst "ATL-123".</summary>
    class function KeyExample(const AProvider: string): string; static;
    /// <summary>Beispiel und Lesen der Kennung für den Dialog „verknüpfen“.</summary>
    class function Form(const AProvider: string): TAtlasLinkKeyForm; static;
  end;

implementation

uses
  System.StrUtils;

// Adresse eines Issues: letzter Pfadteil (".../issue/ATL-12", ".../issues/753").
function KeyFromAddress(const AText: string): string;
begin
  Result := AText;
  if not (StartsText('https://', Result) or StartsText('http://', Result)) then
  begin
    Exit;
  end;
  while EndsStr('/', Result) do
  begin
    Delete(Result, Length(Result), 1);
  end;
  Result := Copy(Result, LastDelimiter('/', Result) + 1, MaxInt);
  if Pos('?', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('?', Result) - 1);
  end;
  if Pos('#', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('#', Result) - 1);
  end;
end;

function OnlyChars(const AText: string; const AChars: TSysCharSet): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 1 to Length(AText) do
  begin
    if not CharInSet(AText[mIndex], AChars) then
    begin
      Exit(False);
    end;
  end;
end;

// GitHub: #753 oder 753.
function GitHubKeyOf(const AText: string): string;
var
  mText: string;
begin
  Result := '';
  mText := AText;
  if StartsStr('#', mText) then
  begin
    Delete(mText, 1, 1);
  end;
  if (mText <> '') and OnlyChars(mText, ['0'..'9']) and (StrToIntDef(mText, 0) > 0) then
  begin
    Result := '#' + IntToStr(StrToIntDef(mText, 0));
  end;
end;

// YouTrack: PROJ-123.
function YouTrackKeyOf(const AText: string): string;
begin
  Result := '';
  if (AText = '') or (Pos('-', AText) < 2) or (Pos('-', AText) = Length(AText)) then
  begin
    Exit;
  end;
  if OnlyChars(AText, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
  begin
    Result := UpperCase(AText);
  end;
end;

class function TAtlasTrackerKeys.KeyExample(const AProvider: string): string;
begin
  if SameText(AProvider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := '#753';
  end
  else
  begin
    Result := 'ATL-123';
  end;
end;

class function TAtlasTrackerKeys.Form(const AProvider: string): TAtlasLinkKeyForm;
var
  mProvider: string;
begin
  mProvider := AProvider;
  Result.Example := KeyExample(mProvider);
  Result.KeyOf :=
    function(AInput: string): string
    begin
      Result := TAtlasTrackerKeys.KeyOf(mProvider, AInput);
    end;
end;

class function TAtlasTrackerKeys.KeyOf(const AProvider, AInput: string): string;
var
  mText: string;
begin
  mText := KeyFromAddress(Trim(AInput));
  if SameText(AProvider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := GitHubKeyOf(mText);
  end
  else
  begin
    Result := YouTrackKeyOf(mText);
  end;
end;

end.
