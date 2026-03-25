var { useState, useEffect, useCallback, useMemo } = React;

var GRAPHQL_URL = (typeof window !== 'undefined' && window.__NEXT_DATA__ && window.__NEXT_DATA__.runtimeConfig && window.__NEXT_DATA__.runtimeConfig.NEXT_PUBLIC_GRAPHQL_ENDPOINT) || 'http://localhost:4010/graphql';

function StrategicDashboard() {
  var [isChatOpen, setIsChatOpen] = useState(false);
  var [data, setData] = useState(null);
  var [isLoading, setIsLoading] = useState(true);
  var [error, setError] = useState(null);

  var chatContext = useMemo(function() {
    return 'You are the Strategy AI for the CEO of a global building technology company (similar to Johnson Controls). The company has $25.9B baseline revenue with a $5.3B revenue opportunity to reach $31.3B by 2027. Key metrics: ROIC 32.2%, Revenue growth YoY -14.3%, EBITA margin 12.8%. Growth levers include: Portfolio optimization through M&A ($3B), Operating model unlock ($3B), Digital and analytics ($3B), Aftermarket service expansion ($1.2B incremental from $7B to $8.2B), Sustainability/decarbonization ($2B). Aftermarket service is the core focus: PSA attach rate 32% (target 35%), PSA contract penetration 21% (target 25%). Use the si_trajectory semantic layer to query customer, contract, equipment, and revenue data. Always provide quantified recommendations.';
  }, []);

  var chatPrompts = ['Where should we allocate growth capital in 2025?', 'Which growth lever has the highest near-term ROI?', 'Compare our aftermarket attach rates vs benchmarks', 'What M&A targets should we prioritize?'];

  var fetchData = useCallback(function() {
    setIsLoading(true);
    var sql = "SELECT cm.region, COUNT(DISTINCT cm.cust_id) as customers, SUM(sc.annual_value) as total_contract_value, COUNT(sc.contract_id) as contracts FROM trajectory.customer_master cm LEFT JOIN trajectory.service_contracts sc ON cm.cust_id = sc.cust_id WHERE cm.continued_business = 'Continued Business' GROUP BY cm.region ORDER BY total_contract_value DESC";
    var query = '{ si_trajectory { executeSQL(query: "' + sql.replace(/"/g, '\\"') + '") { success rows } } }';

    fetch(GRAPHQL_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ query: query })
    })
    .then(function(r) { return r.json(); })
    .then(function(result) {
      if (result.data && result.data.si_trajectory) {
        var parsed = JSON.parse(result.data.si_trajectory.executeSQL.rows || '[]');
        setData(parsed);
      }
      setIsLoading(false);
    })
    .catch(function(err) { setError(err.message); setIsLoading(false); });
  }, [GRAPHQL_URL]);

  useEffect(function() { fetchData(); }, []);

  var growthLevers = [
    { label: 'Portfolio optimization through M&A', value: '$3B', incremental: '$3B' },
    { label: 'Unlock from operating model', value: '$3B', incremental: '-' },
    { label: 'Digital and analytics capabilities', value: '$3B', incremental: '$3B' },
    { label: 'Aftermarket service expansion', value: '$5.3B', incremental: '$1.2B' },
    { label: 'Sustainability and decarbonization', value: '$2B', incremental: '$2B' }
  ];

  return (
    <div className="p-6">
      <div className="flex items-center justify-between mb-6">
        <h1 className="text-2xl font-bold text-gray-900">Welcome, Joakim</h1>
        <button onClick={function(){setIsChatOpen(true);}} className="flex items-center gap-2 px-4 py-2.5 rounded-lg bg-purple-600 text-white text-sm font-semibold hover:bg-purple-700">
          <Sparkles size={16}/> Ask Strategy Agent
        </button>
      </div>

      <Card className="p-6 mb-6">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-bold text-gray-900">Global Building Solutions value creation opportunities</h2>
          <div className="flex items-center gap-6">
            <div className="text-center"><p className="text-[10px] text-gray-500 uppercase">ROIC</p><p className="text-lg font-bold text-emerald-600">32.2%</p></div>
            <div className="text-center"><p className="text-[10px] text-gray-500 uppercase">Revenue growth YoY</p><p className="text-lg font-bold text-red-500">-14.3%</p></div>
            <div className="text-center"><p className="text-[10px] text-gray-500 uppercase">EBITA margin</p><p className="text-lg font-bold text-blue-600">12.8%</p></div>
          </div>
        </div>
        <div className="flex items-center gap-8 mb-5 pb-4 border-b border-gray-100">
          <div><p className="text-sm text-gray-500">Baseline revenue</p><p className="text-3xl font-bold">$25.9B</p><span className="text-[10px] bg-gray-100 px-2 py-0.5 rounded">2024 Actual</span></div>
          <div className="flex-1 flex justify-center"><div className="h-1 w-24 bg-gradient-to-r from-purple-400 to-purple-600 rounded-full"></div></div>
          <div><p className="text-sm text-purple-600 font-semibold">Total revenue opportunity</p><p className="text-3xl font-bold text-purple-600">$5.3B</p></div>
          <div className="flex-1 flex justify-center"><div className="h-1 w-24 bg-gradient-to-r from-purple-600 to-purple-800 rounded-full"></div></div>
          <div><p className="text-sm text-gray-500">Target state revenue</p><p className="text-3xl font-bold">$31.3B</p><span className="text-[10px] bg-gray-100 px-2 py-0.5 rounded">2027 Target</span></div>
        </div>
        <DataTable
          columns={[
            { header: 'Growth revenue', accessor: 'label' },
            { header: 'Revenue value', accessor: 'value', align: 'right' },
            { header: 'Incremental revenue', accessor: 'incremental', align: 'right' }
          ]}
          data={growthLevers}
        />
      </Card>

      {data && data.length > 0 && (
        <Card className="p-6 mb-6">
          <h2 className="text-lg font-bold text-gray-900 mb-4">Regional Service Portfolio (Live Data)</h2>
          <DataTable
            columns={[
              { header: 'Region', accessor: 'region' },
              { header: 'Customers', accessor: 'customers', align: 'right' },
              { header: 'Contract Value', accessor: 'total_contract_value', align: 'right', format: function(v) { return '$' + Number(v).toLocaleString(); } },
              { header: 'Active Contracts', accessor: 'contracts', align: 'right' }
            ]}
            data={data}
          />
        </Card>
      )}

      {isLoading && <div className="text-center py-8"><p className="text-sm text-gray-500">Loading live data from Vera Hub...</p></div>}
      {error && <Card className="p-4 mb-6 border-amber-200 bg-amber-50"><p className="text-sm text-amber-800">Data connection: {error}. Static data shown above.</p></Card>}

      <BaseModal isOpen={isChatOpen} onClose={function(){setIsChatOpen(false);}} zIndex={200}>
        <BaseModalContent className="w-full max-w-2xl flex flex-col overflow-hidden" onClick={function(e){e.stopPropagation();}}>
          <div className="overflow-hidden p-5 flex flex-col" style={{height:'80vh'}}>
            <div className="flex-1 min-h-0">
              <VeraChat title="Strategy Agent" welcomeMessage="I can analyze value creation opportunities across all growth levers, benchmark against competitors, and recommend capital allocation priorities with quantified impact." placeholder="Ask about growth strategy..." examplePrompts={chatPrompts} agentId="knowledge:graph-explorer" systemPrompt={chatContext} />
            </div>
          </div>
        </BaseModalContent>
      </BaseModal>
    </div>
  );
}

render(<StrategicDashboard />);
