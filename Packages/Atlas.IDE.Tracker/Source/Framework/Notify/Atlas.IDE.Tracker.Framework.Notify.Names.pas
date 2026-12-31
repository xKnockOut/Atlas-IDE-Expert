/// <summary>issues.notify.scope lesen und schreiben: wovon Atlas bei Issues meldet.</summary>
/// <remarks>
/// issues.notify.scope (#1271, #2435, #2461): kommagetrennte Namen ("assigned,created,starred,mentioned"); unbekannte
/// fallen weg, die Reihenfolge ist fest, leer = nichts. Bis 2.5 stand dort ein einzelner Name: "assignedOrCreated" (die
/// alte Vorgabe) gilt als neue Vorgabe, "watched" als alles. Neben neuen Namen in einer Liste meint
/// "assignedOrCreated" zugewiesen und erstellt, "watched" beobachtet.
/// </remarks>
unit Atlas.IDE.Tracker.Framework.Notify.Names;

interface

uses
  Atlas.IDE.Tracker.Framework.Notify.Contract;

type
  /// <summary>Namen der Gründe in der Einstellung.</summary>
  TAtlasIssueNotifyNames = class
  public const
    /// <summary>Vorgabe: zugewiesen, von mir erstellt, erwähnt.</summary>
    cDefault = 'assigned,created,mentioned';
  public
    /// <summary>Gründe aus dem Text AText; unbekannte Namen fallen weg. Kennt AText keinen einzigen Namen und ist nicht
    /// leer, gilt die Vorgabe.</summary>
    class function Parse(const AText: string): TAtlasIssueNotifyParts; static;
    /// <summary>Gründe AParts als kommagetrennter Text in fester Reihenfolge.</summary>
    class function Text(AParts: TAtlasIssueNotifyParts): string; static;
    /// <summary>Bekannte Namen in fester Reihenfolge, alte Werte übersetzt.</summary>
    class function Normalize(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Name je Grund.</summary>
  cNames: array[TAtlasIssueNotifyPart] of string = ('assigned', 'created', 'starred', 'mentioned');
  /// <summary>Alter Wert für alles bis 2.5.</summary>
  cOldAll = 'watched';
  /// <summary>Alte Vorgabe bis 2.5.</summary>
  cOldDefault = 'assignedOrCreated';

/// <summary>Gründe, deren Namen in AText stehen; AOld: Gründe zu alten Namen neben ihnen.</summary>
function KnownParts(const AText: string; out AOld: TAtlasIssueNotifyParts): TAtlasIssueNotifyParts;
var
  mName: string;
  mPart: TAtlasIssueNotifyPart;
begin
  Result := [];
  AOld := [];
  for mName in AText.Split([',', ';', ' ']) do
  begin
    for mPart := Low(TAtlasIssueNotifyPart) to High(TAtlasIssueNotifyPart) do
    begin
      if SameText(Trim(mName), cNames[mPart]) then
      begin
        Include(Result, mPart);
      end;
    end;
    if SameText(Trim(mName), cOldAll) then
    begin
      Include(AOld, TAtlasIssueNotifyPart.Starred);
    end
    else if SameText(Trim(mName), cOldDefault) then
    begin
      AOld := AOld + [TAtlasIssueNotifyPart.Assigned, TAtlasIssueNotifyPart.Created];
    end;
  end;
end;

{ TAtlasIssueNotifyNames }

class function TAtlasIssueNotifyNames.Parse(const AText: string): TAtlasIssueNotifyParts;
var
  mOld: TAtlasIssueNotifyParts;
begin
  Result := KnownParts(AText, mOld);
  if Result <> [] then
  begin
    Result := Result + mOld;
  end
  else if TAtlasIssueNotifyPart.Starred in mOld then
  begin
    Result := [Low(TAtlasIssueNotifyPart)..High(TAtlasIssueNotifyPart)];
  end
  // Auch die alte Vorgabe landet hier: Wer sie hatte, konnte Erwähnungen nicht abwählen.
  else if Trim(AText) <> '' then
  begin
    Result := KnownParts(cDefault, mOld);
  end;
end;

class function TAtlasIssueNotifyNames.Text(AParts: TAtlasIssueNotifyParts): string;
var
  mPart: TAtlasIssueNotifyPart;
begin
  Result := '';
  for mPart in AParts do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + cNames[mPart];
  end;
end;

class function TAtlasIssueNotifyNames.Normalize(const AText: string): string;
begin
  Result := Text(Parse(AText));
end;

end.
