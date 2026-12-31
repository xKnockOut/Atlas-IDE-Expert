/// <summary>Zustimmung zu mehreren Aufgaben vor dem Build: welche dürfen starten, nach welchen fragt Atlas noch.
/// </summary>
/// <remarks>
/// Ohne Zustimmungen (nil) startet nichts von selbst.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.TrustRules;

interface

uses
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Trust;

type
  TAtlasTaskTrustRules = class
  public
    /// <summary>Die Aufgaben von ATasks, nach denen Check vor dem Build noch fragen würde; ohne ATrust
    /// keine.</summary>
    class function Pending(const ATrust: IAtlasTaskTrust; const AProject: string;
      const ATasks: TAtlasTaskDefinitions): TAtlasTaskDefinitions; static;
    /// <summary>Check über ATrust; ohne ATrust (nil) startet nichts von selbst.</summary>
    class function Allows(const ATrust: IAtlasTaskTrust; const AProject: string; const ATask: TAtlasTaskDefinition;
      AKind: TAtlasTaskTrustKind): Boolean; static;
    /// <summary>Die Aufgaben von ATasks, die im Projekt AProject vor dem Build von selbst starten dürfen; AAsk fragt
    /// (Check), sonst zählt nur die gemerkte Zustimmung (Known). ARefused nennt die übrigen.</summary>
    class function Filter(const ATrust: IAtlasTaskTrust; const AProject: string; const ATasks: TAtlasTaskDefinitions;
      AAsk: Boolean; out ARefused: TArray<string>): TAtlasTaskDefinitions; static;
  end;

implementation

{ TAtlasTaskTrustRules }

class function TAtlasTaskTrustRules.Pending(const ATrust: IAtlasTaskTrust; const AProject: string;
  const ATasks: TAtlasTaskDefinitions): TAtlasTaskDefinitions;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := nil;
  if ATrust = nil then
  begin
    Exit;
  end;
  for mTask in ATasks do
  begin
    if ATrust.WouldAsk(AProject, mTask, TAtlasTaskTrustKind.BeforeBuild) then
    begin
      Result := Result + [mTask];
    end;
  end;
end;

class function TAtlasTaskTrustRules.Allows(const ATrust: IAtlasTaskTrust; const AProject: string;
  const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
begin
  Result := (ATrust <> nil) and ATrust.Check(AProject, ATask, AKind);
end;

class function TAtlasTaskTrustRules.Filter(const ATrust: IAtlasTaskTrust; const AProject: string;
  const ATasks: TAtlasTaskDefinitions; AAsk: Boolean; out ARefused: TArray<string>): TAtlasTaskDefinitions;
var
  mTask: TAtlasTaskDefinition;
  mAllowed: Boolean;
begin
  Result := nil;
  ARefused := nil;
  for mTask in ATasks do
  begin
    mAllowed := False;
    if (ATrust <> nil) and AAsk then
    begin
      mAllowed := ATrust.Check(AProject, mTask, TAtlasTaskTrustKind.BeforeBuild);
    end
    else if ATrust <> nil then
    begin
      mAllowed := ATrust.Known(AProject, mTask, TAtlasTaskTrustKind.BeforeBuild);
    end;
    if mAllowed then
    begin
      Result := Result + [mTask];
    end
    else
    begin
      ARefused := ARefused + [mTask.Name];
    end;
  end;
end;

end.
