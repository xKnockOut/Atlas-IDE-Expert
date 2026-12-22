/// <summary>Links zum Pull Request eines Commits im Hover der Zeilenhistorie, ohne Fenster.</summary>
/// <remarks>
/// Links zum Pull Request eines Commits im Hover der Zeilenhistorie (#2588):
/// je Pull Request eine Zeile mit Titel und Zustand (öffnet ihn im Browser)
/// und, wenn er einen Text hat, „Begründung anzeigen …“ (öffnet ihn in der
/// Issue-Vorschau; GitHub führt Pull Requests auch als Issues).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BlamePulls;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls;

type
  /// <summary>Was ein Link im Hover der Zeilenhistorie öffnet.</summary>
  TAtlasBlameLink = record
    /// <summary>Tracker von Key.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Kennung des Issues bzw. "#418" des Pull Requests.</summary>
    Key: string;
    /// <summary>Im Browser statt in der Issue-Vorschau.</summary>
    Browse: Boolean;
    /// <summary>Link auf AKey im Tracker ATarget.</summary>
    class function Create(const ATarget: TAtlasTrackerTarget; const AKey: string; ABrowse: Boolean): TAtlasBlameLink;
      static;
  end;

  /// <summary>Zeilen und Links zu den Pull Requests eines Commits.</summary>
  TAtlasBlamePulls = class
  public const
    /// <summary>Höchstens so viele Pull Requests im Hover.</summary>
    cMaxPulls = 3;
  public
    /// <summary>Links zu den Pull Requests von AView; ALines sind ihre Texte in derselben Reihenfolge.</summary>
    class function Links(const AView: TAtlasCommitPullView; out ALines: TArray<string>): TArray<TAtlasBlameLink>;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip;

{ TAtlasBlameLink }

class function TAtlasBlameLink.Create(const ATarget: TAtlasTrackerTarget; const AKey: string;
  ABrowse: Boolean): TAtlasBlameLink;
begin
  Result.Target := ATarget;
  Result.Key := AKey;
  Result.Browse := ABrowse;
end;

{ TAtlasBlamePulls }

class function TAtlasBlamePulls.Links(const AView: TAtlasCommitPullView; out ALines: TArray<string>):
  TArray<TAtlasBlameLink>;
var
  mIndex: Integer;
  mPull: TAtlasCommitPull;
  mKey: string;
begin
  ALines := nil;
  Result := nil;
  for mIndex := 0 to High(AView.Pulls) do
  begin
    if mIndex >= cMaxPulls then
    begin
      Break;
    end;
    mPull := AView.Pulls[mIndex];
    mKey := '#' + IntToStr(mPull.Number);
    ALines := ALines + [TAtlasIssueTip.PullLink(mPull)];
    Result := Result + [TAtlasBlameLink.Create(AView.Target, mKey, True)];
    if Trim(mPull.Body) <> '' then
    begin
      ALines := ALines + [TAtlasIssueTip.ReasonLink];
      Result := Result + [TAtlasBlameLink.Create(AView.Target, mKey, False)];
    end;
  end;
end;

end.
