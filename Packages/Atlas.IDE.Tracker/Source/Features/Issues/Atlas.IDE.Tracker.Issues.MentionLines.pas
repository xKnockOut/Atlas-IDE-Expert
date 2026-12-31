/// <summary>Methode, auf die ein Permalink in einem Issue zeigt.</summary>
/// <remarks>
/// Ein Permalink („/blob/&lt;commit&gt;/…/Datei.pas#L10“) meint eine Zeile in einem
/// alten Stand (#2139). Statt sie über Unterschiede auf heute umzurechnen, liest
/// Atlas den Stand dieses Commits aus der Versionsverwaltung und nimmt die Methode,
/// in deren Rumpf die Zeile dort lag: Ihr Name gilt auch, wenn sie seither
/// verschoben oder geändert wurde. Ohne Commit („Datei.pas:120“), außerhalb jeder
/// Methode oder wenn der Stand fehlt (anderes Repository, Datei umbenannt), zählt
/// nur die Unit. Läuft im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.MentionLines;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.Mentions;

type
  /// <summary>Text von AFileName im Stand ACommit; False, wenn es ihn nicht gibt.</summary>
  TAtlasMentionFileAt = reference to function(const AFileName, ACommit: string; out AText: string): Boolean;

  /// <summary>Trägt in Permalinks die genannte Methode ein.</summary>
  TAtlasMentionLines = class
  public const
    /// <summary>Höchstens so viele Stände werden je Auswertung gelesen (jeder ein Aufruf der Versionsverwaltung).
    /// </summary>
    cMaxReads = 50;
  public
    /// <summary>Setzt Symbol der Permalinks in AMentions; AIndex nennt die Datei der Unit, AFileAt liest ihren
    /// Stand (nil = nichts nachschlagen).</summary>
    class procedure Resolve(AIndex: TAtlasMentionIndex; const AFileAt: TAtlasMentionFileAt;
      var AMentions: TArray<TAtlasIssueMention>); static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.Text.PathKeys,
  Atlas.IDE.Tracker.Issues.Internals.MentionHeads;

{ TAtlasMentionLines }

class procedure TAtlasMentionLines.Resolve(AIndex: TAtlasMentionIndex; const AFileAt: TAtlasMentionFileAt;
  var AMentions: TArray<TAtlasIssueMention>);
var
  mTexts: TDictionary<string, string>;
  mFileName, mKey, mText: string;
  mIndex: Integer;
begin
  if not Assigned(AFileAt) then
  begin
    Exit;
  end;
  mTexts := TDictionary<string, string>.Create;
  try
    for mIndex := 0 to High(AMentions) do
    begin
      mFileName := AIndex.FileOf(AMentions[mIndex].UnitName);
      if (AMentions[mIndex].Kind <> TAtlasMentionKind.Permalink) or (mFileName = '') then
      begin
        Continue;
      end;
      mKey := TPathKeys.KeyOf(mFileName) + '|' + AMentions[mIndex].Commit;
      if not mTexts.TryGetValue(mKey, mText) then
      begin
        if (mTexts.Count >= cMaxReads) or not AFileAt(mFileName, AMentions[mIndex].Commit, mText) then
        begin
          mText := '';
        end;
        mTexts.AddOrSetValue(mKey, mText);
      end;
      AMentions[mIndex].Symbol := TAtlasMentionHeads.MemberOf(
        TAtlasMethodToggle.MethodNameAt(mText, AMentions[mIndex].Line));
    end;
  finally
    mTexts.Free;
  end;
end;

end.
