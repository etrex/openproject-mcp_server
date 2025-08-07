#!/usr/bin/env node

const http = require('http');
const readline = require('readline');

// MCP server URL
const MCP_SERVER_URL = 'http://localhost:3000/mcp';

// Create readline interface for stdin/stdout
const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout,
  terminal: false
});

// Function to send HTTP request to MCP server
async function sendToMCPServer(jsonData) {
  return new Promise((resolve, reject) => {
    const postData = JSON.stringify(jsonData);
    
    const options = {
      hostname: 'localhost',
      port: 3000,
      path: '/mcp',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(postData)
      }
    };

    const req = http.request(options, (res) => {
      let data = '';
      
      res.on('data', (chunk) => {
        data += chunk;
      });
      
      res.on('end', () => {
        try {
          const response = JSON.parse(data);
          resolve(response);
        } catch (error) {
          reject(new Error(`Invalid JSON response: ${error.message}`));
        }
      });
    });

    req.on('error', (error) => {
      reject(error);
    });

    req.write(postData);
    req.end();
  });
}

// Handle incoming JSON-RPC messages
rl.on('line', async (line) => {
  try {
    const request = JSON.parse(line.trim());
    
    // Forward the request to our HTTP MCP server
    const response = await sendToMCPServer(request);
    
    // Ensure the response has a valid ID
    if (response && typeof response === 'object') {
      // If response doesn't have an id, use the request id
      if (response.id === null || response.id === undefined) {
        response.id = request.id || 1;
      }
    }
    
    // Send response back to Claude Desktop
    console.log(JSON.stringify(response));
  } catch (error) {
    // Send error response - try to extract id from request, default to 1
    let requestId = 1;
    try {
      const request = JSON.parse(line.trim());
      requestId = request.id || 1;
    } catch (e) {
      // Use default id if parsing fails
    }
    
    const errorResponse = {
      jsonrpc: "2.0",
      id: requestId,
      error: {
        code: -32603,
        message: `Bridge error: ${error.message}`
      }
    };
    console.log(JSON.stringify(errorResponse));
  }
});

// Handle process termination
process.on('SIGINT', () => {
  process.exit(0);
});

process.on('SIGTERM', () => {
  process.exit(0);
});

// Keep the process alive
process.stdin.resume();