var { useState, useEffect, useCallback, useMemo } = React;

var GRAPHQL_URL = (typeof window !== 'undefined' && window.__NEXT_DATA__ && window.__NEXT_DATA__.runtimeConfig && window.__NEXT_DATA__.runtimeConfig.NEXT_PUBLIC_GRAPHQL_ENDPOINT) || 'http://localhost:4010/graphql';

function FunctionalDashboard() {
  var [isChatOpen, setIsChatOpen] = useState(false);
  var [contractData, setContractData] = useState(null);
  var [regionData, setRegionData] = useState(null);
  var [isLoading, setIsLoading] = useState(true);

  var chatContext = useMemo(function() {
    return 'You are the Commercial Growth Agent for Helen, VP of Aftermarket Services. Current service revenue is $7B (2024 Actual). Incremental aftermarket sales opportunity is $1.2B. Target service revenue is $8.2B by 2027. Key growth initiatives: L&M attach rate (32% current, 35% target = $700M incremental), PSA contract penetration (21% current, 25% target = $300M), Connected Services IoT (8% to 15% = $120M), Parts lifecycle extension (44% to 52% = $80M). Use the si_trajectory semantic layer to query service contracts, customer health, regional performance, and revenue data. Focus on actionable insights for service growth.';
  }, []);

  var chatPrompts = ['Forecast L&M attach rate improvement to 35%', 'Which accounts have expiring PSA contracts?', 'Model service margin by region', 'Top 20 PSA conversion targets'];

  var fetchContracts = useCallback(function() {
    setIsLoading(true);
    var sql = "SELECT sc.contract_type, COUNT(*) as count, SUM(sc.annual_value) as total_value, AVG(sc.renewal_probability) as avg_renewal FROM trajectory.service_contracts sc WHERE sc.status != 'Expired' GROUP BY sc.contract_type ORDER BY total_value DESC";
    var query = '{ si_trajectory { executeSQL(query: "' + sql.replace(/"/g, '\\"') + '") { success rows } } }';

    fetch(GRAPHQL_URL, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ query: query }) })
    .then(function(r) { return r.json(); })
    .then(function(result) {
      if (result.data && result.data.si_trajectory) { setContractData(JSON.parse(result.data.si_trajectory.executeSQL.rows || '[]')); }
      setIsLoading(false);
    })
    .catch(function() { setIsLoading(false); });
  }, [GRAPHQL_URL]);

  var fetchRegions = useCallback(function() {
    var sql = "SELECT region, SUM(total_revenue) as revenue, SUM(contract_count) as contracts FROM trajectory.service_revenue_by_region WHERE year = 2025 GROUP BY region ORDER BY revenue DESC";
    var query = '{ si_trajectory { executeSQL(query: "' + sql.replace(/"/g, '\\"') + '") { success rows } } }';

    fetch(GRAPHQL_URL, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ query: query }) })
    .then(function(r) { return r.json(); })
    .then(function(result) {
      if (result.data && result.data.si_trajectory) { setRegionData(JSON.parse(result.data.si_trajectory.executeSQL.rows || '[]')); }
    })
    .catch(function() {});
  }, [GRAPHQL_URL]);

  useEffect(function() { fetchContracts(); fetchRegions(); }, []);

  var growthMetrics = [
    { initiative: 'L&M — Increase revenue to 35% of equipment sales', current: '32%', target: '35%', incremental: '$700M' },
    { initiative: 'PSA — Achieve 25% service contract penetration', current: '21%', target: '25%', incremental: '$300M' },
    { initiative: 'Connected Services — IoT monitoring bundles', current: '8%', target: '15%', incremental: '$120M' },
    { initiative: 'Parts & Repair — Extend lifecycle coverage', current: '44%', target: '52%', incremental: '$80M' }
  ];

  return (
    <div className="p-6">
      <div className="flex items-center justify-between mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Welcome, Helen</h1>
        <button onClick={function(){setIsChatOpen(true);}} className="flex items-center gap-2 px-4 py-2.5 rounded-lg bg-purple-600 text-white text-sm font-semibold hover:bg-purple-700">
          <Sparkles size={16}/> Ask Commercial Growth Agent
        </button>
      </div>

      <Card className="p-6 mb-6">
        <h2 className="text-lg font-bold text-gray-900 mb-4">Aftermarket service growth objectives</h2>
        <div className="flex items-center gap-8 mb-5 pb-4 border-b border-gray-100">
          <div><p className="text-sm text-gray-500">Current service revenue</p><p className="text-3xl font-bold">$7B</p><span className="text-[10px] bg-gray-100 px-2 py-0.5 rounded">2024 Actual</span></div>
          <div className="flex-1 flex justify-center"><div className="h-1 w-24 bg-gradient-to-r from-purple-400 to-purple-600 rounded-full"></div></div>
          <div><p className="text-sm text-purple-600 font-semibold">Incremental opportunity</p><p className="text-3xl font-bold text-purple-600">$1.2B</p></div>
          <div className="flex-1 flex justify-center"><div className="h-1 w-24 bg-gradient-to-r from-purple-600 to-purple-800 rounded-full"></div></div>
          <div><p className="text-sm text-gray-500">Target service revenue</p><p className="text-3xl font-bold">$8.2B</p><span className="text-[10px] bg-gray-100 px-2 py-0.5 rounded">2027 Goal</span></div>
        </div>
        <DataTable
          columns={[
            { header: 'Growth revenue', accessor: 'initiative' },
            { header: 'Current', accessor: 'current', align: 'center' },
            { header: 'Target (Benchmark)', accessor: 'target', align: 'center' },
            { header: 'Incremental revenue', accessor: 'incremental', align: 'right' }
          ]}
          data={growthMetrics}
        />
      </Card>

      {contractData && contractData.length > 0 && (
        <Card className="p-6 mb-6">
          <h2 className="text-lg font-bold text-gray-900 mb-4">Service Contract Portfolio (Live Data)</h2>
          <DataTable
            columns={[
              { header: 'Contract Type', accessor: 'contract_type' },
              { header: 'Count', accessor: 'count', align: 'right' },
              { header: 'Total Value', accessor: 'total_value', align: 'right', format: function(v) { return '$' + Number(v).toLocaleString(); } },
              { header: 'Avg Renewal Prob.', accessor: 'avg_renewal', align: 'right', format: function(v) { return (Number(v) * 100).toFixed(0) + '%'; } }
            ]}
            data={contractData}
          />
        </Card>
      )}

      {regionData && regionData.length > 0 && (
        <Card className="p-6 mb-6">
          <h2 className="text-lg font-bold text-gray-900 mb-4">Regional Performance 2025 (Live Data)</h2>
          <DataTable
            columns={[
              { header: 'Region', accessor: 'region' },
              { header: 'Revenue', accessor: 'revenue', align: 'right', format: function(v) { return '$' + Number(v).toLocaleString(); } },
              { header: 'Contracts', accessor: 'contracts', align: 'right' }
            ]}
            data={regionData}
          />
        </Card>
      )}

      {isLoading && <div className="text-center py-8"><p className="text-sm text-gray-500">Loading live data from Vera Hub...</p></div>}

      <BaseModal isOpen={isChatOpen} onClose={function(){setIsChatOpen(false);}} zIndex={200}>
        <BaseModalContent className="w-full max-w-2xl flex flex-col overflow-hidden" onClick={function(e){e.stopPropagation();}}>
          <div className="overflow-hidden p-5 flex flex-col" style={{height:'80vh'}}>
            <div className="flex-1 min-h-0">
              <VeraChat title="Commercial Growth Agent" welcomeMessage="I can help forecast service attach rates, identify PSA conversion targets, and model regional margin improvements using live service data." placeholder="Ask about aftermarket growth..." examplePrompts={chatPrompts} agentId="knowledge:graph-explorer" systemPrompt={chatContext} />
            </div>
          </div>
        </BaseModalContent>
      </BaseModal>
    </div>
  );
}

render(<FunctionalDashboard />);
